# Read-only description of the definitive 11 November Wooclap exports.
# Run from the EUAqua RStudio project. No identity matching or text coding.
local({
  previous_locale <- Sys.getlocale('LC_CTYPE')
  on.exit(Sys.setlocale('LC_CTYPE', previous_locale), add=TRUE)
  if(!nzchar(Sys.setlocale('LC_CTYPE','en_US.UTF-8'))) stop('A UTF-8 locale is required.')
  stopifnot(requireNamespace('readxl', quietly=TRUE), requireNamespace('jsonlite', quietly=TRUE))
  raw_dir <- file.path('data','raw','fg-ita-11112026','05_Wooclap_raw')
  out_dir <- file.path('outputs','fg-ita-11112026','wooclap','descriptive')
  dir.create(out_dir, recursive=TRUE, showWarnings=FALSE)
  closed <- c(3:10,13:18)
  results <- list(); overview <- list(); text_availability <- list()
  nonblank <- function(x) !is.na(x) & nzchar(gsub('(*UTF)[\\s\\p{Z}\\x{200B}\\x{FEFF}]','',enc2utf8(as.character(x)),perl=TRUE))
  for (group in c('A','B')) {
    path <- file.path(raw_dir,paste0('IT_EUAQUA_FG_GROUP_',group,'_ITA-results.xlsx'))
    before <- tools::md5sum(path)
    main <- as.data.frame(readxl::read_excel(path,sheet='Risultati principali',col_types='text',.name_repair='minimal'))
    # The export includes one summary footer explicitly labelled Media.
    footer <- which(tolower(trimws(main[[2]])) == 'media')
    stopifnot(length(footer)==1L, all(is.na(unlist(main[footer,4:22])) | unlist(main[footer,4:22]) %in% c('', '/')))
    records <- main[-footer,,drop=FALSE]
    stopifnot(nrow(records)==5L, all(nonblank(records[[1]])), !anyDuplicated(records[[1]]))
    overview[[group]] <- data.frame(Group=group,Source_account_records=nrow(records),Summary_footer_rows=length(footer))
    for(q in closed) {
      key <- paste0('Q',q)
      x <- as.data.frame(readxl::read_excel(path,sheet=key,col_names=FALSE,col_types='text',.name_repair='minimal'))
      stopifnot(x[3,1]=='Scelta',x[3,2]=='Numero di voti')
      opts <- which(seq_len(nrow(x))>3 & !is.na(suppressWarnings(as.numeric(x[[2]]))) & !x[[1]] %in% c('Via SMS','Via web'))
      counts <- as.integer(x[opts,2]); stopifnot(length(counts)>0,all(counts>=0))
      n <- sum(as.integer(x[x[[1]] %in% c('Via SMS','Via web'),2]),na.rm=TRUE)
      stopifnot(n<=nrow(records))
      if(!q %in% c(3,4)) stopifnot(sum(counts)==n)
      if(q %in% c(3,4)) stopifnot(sum(counts)<=3*n,all(counts<=n))
      # Reconcile the multiple-choice labels privately against source account cells.
      if(q %in% c(3,4)) {
        raw <- records[[q+3L]]
        hit <- vapply(as.character(x[opts,1]),function(label) sum(!is.na(raw) & grepl(label,raw,fixed=TRUE)),integer(1))
        stopifnot(identical(as.integer(hit),counts))
      }
      # Independently reconcile the single-choice counts against export account cells.
      if(!q %in% c(3,4)) {
        raw <- records[[q+3L]]
        hit <- vapply(as.character(x[opts,1]),function(label) sum(vapply(raw,function(v) !is.na(v) && (identical(v,label) || startsWith(v,paste0(label,' ['))),logical(1))),integer(1))
        stopifnot(identical(as.integer(hit),counts))
      }
      d <- data.frame(Group=group,Activity=key,Option_order=seq_along(opts),Original_label=x[opts,1],Count=counts,Exported_respondents=n,Percent=if(n>0)100*counts/n else NA_real_,Source_account_records=nrow(records),Accounts_without_exported_response=nrow(records)-n,Multiple_selection=q %in% c(3,4))
      results[[paste(group,key)]] <- d
    }
    for(q in c(2,11,12)) {
      key <- paste0('Q',q);x <- as.data.frame(readxl::read_excel(path,sheet=key,col_names=FALSE,col_types='text',.name_repair='minimal'))
      n <- sum(as.integer(x[x[[1]] %in% c('Via SMS','Via web'),2]),na.rm=TRUE)
      text_availability[[paste(group,key)]] <- data.frame(Group=group,Activity=key,Exported_respondents=n,Source_account_records=nrow(records),Accounts_without_exported_response=nrow(records)-n)
    }
    stopifnot(identical(before,tools::md5sum(path)))
  }
  wooclap_fg_ita_11112026 <- list(frequencies=do.call(rbind,results),overview=do.call(rbind,overview),free_text_availability=do.call(rbind,text_availability))
  for(nm in names(wooclap_fg_ita_11112026)) write.csv(wooclap_fg_ita_11112026[[nm]],file.path(out_dir,paste0(nm,'.csv')),row.names=FALSE,na='')
  jsonlite::write_json(wooclap_fg_ita_11112026,file.path(out_dir,'slide_aggregates.json'),dataframe='rows',pretty=TRUE,auto_unbox=TRUE,na='null')
  assign('wooclap_fg_ita_11112026',wooclap_fg_ita_11112026,envir=.GlobalEnv)
  message('Verified 14 closed activities per group. Original files preserved. Groups remain separate. Free text: response availability only.')
})
