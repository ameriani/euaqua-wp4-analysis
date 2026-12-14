// Run from the repository root after sourcing the Wooclap descriptive R script.
// This renderer reuses aggregate outputs and never reads identifiers or free text.
import fs from 'node:fs/promises';import path from 'node:path';import crypto from 'node:crypto';
import os from 'node:os';import {createRequire} from 'node:module';import {pathToFileURL} from 'node:url';
const runtime=process.env.EUAQUA_NODE_RUNTIME || path.join(os.homedir(),'.cache/codex-runtimes/codex-primary-runtime/dependencies/node');
const modulePath=createRequire(import.meta.url).resolve('@oai/artifact-tool',{paths:[runtime]});
const {PresentationFile,FileBlob}=await import(pathToFileURL(modulePath).href);
const root=process.cwd();
const template=process.argv[2];if(!template)throw Error('Provide the existing EUAqua PowerPoint template as the first argument.');
process.env.EUAQUA_WOOCLAP_AGGREGATES=path.join(root,'outputs/fg-ita-11112026/wooclap/descriptive/slide_aggregates.json');
const {build}=await import('./wooclap_fg_slides.mjs');
const p=await PresentationFile.importPptx(await FileBlob.load(template));await build(p);
const out=path.join(root,'outputs/fg-ita-11112026/presentations');await fs.mkdir(out,{recursive:true});
const review=path.join(out,'wooclap_slide_previews');await fs.mkdir(review,{recursive:true});
for(let i=0;i<12;i++){const image=await p.export({slide:p.slides.getItem(i),format:'png',scale:.55});await fs.writeFile(path.join(review,`slide-${i+1}.png`),new Uint8Array(await image.arrayBuffer()));}
const buildDir=path.join(root,'outputs/fg-ita-11112026/wooclap/presentation_build');await fs.mkdir(buildDir,{recursive:true});
const candidate=path.join(buildDir,'candidate.pptx');
await(await PresentationFile.exportPptx(p)).save(candidate);
const skill=path.join(os.homedir(),'.codex/plugins/cache/openai-primary-runtime/presentations/26.1123.11515/skills/presentations');
process.env.RUNTIME_NODE_MODULES=path.join(runtime,'node_modules');
const {finalizePresentation}=await import(pathToFileURL(path.join(skill,'container_tools/artifact_tool_utils.mjs')).href);
await finalizePresentation({workspaceDir:path.join(root,'outputs/fg-ita-11112026'),candidatePath:candidate,finalPath:path.join(out,'EUAqua_FG_2026-11-11_Wooclap_slides.pptx'),explicitTotalSlideCount:12,requiredNativeTableOwnerSlides:[11],requiredNativeChartOwnerSlides:[3,4,5,6,7,8,9,10],materializeLiteralChartWorkbooks:true,pythonExecutable:path.resolve(runtime,'../python/bin/python3'),integrityValidatorPath:path.join(skill,'container_tools/inspect_presentation_package_integrity.py'),layoutValidatorPath:path.join(skill,'container_tools/inspect_presentation_layout_geometry.py'),layoutArgs:['--expected-slide-size-emu','18288000,10287000','--validate-heading-fit','--require-native-table-slide','11'],fontPolicy:{basis:'reference',families:['Montserrat','Roboto','Arial'],referencePath:template,referenceSha256:crypto.createHash('sha256').update(await fs.readFile(template)).digest('hex')},verifyArtifactToolImport:true,receiptPath:path.join(buildDir,'wooclap_validation.json')});
await fs.unlink(candidate);
console.log('Saved the Wooclap PowerPoint and slide previews. Inspect previews after every update.');
