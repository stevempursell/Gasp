// Where things live, worked out from this folder, so the scripts run from any checkout.
import path from 'node:path'; import os from 'node:os'; import { fileURLToPath } from 'node:url';
const HERE = path.dirname(fileURLToPath(import.meta.url));
const fwd = p => p.split(path.sep).join('/');
export const OUT = fwd(path.resolve(HERE, '..'));             // art/collection
export const REPO = fwd(path.resolve(HERE, '../../..'));      // repo root
// staging folder for the PNG cels pushed into Aseprite (temporary; override with GASP_STAGE)
export const STG = fwd(process.env.GASP_STAGE || path.join(os.tmpdir(), 'gasp-art-stage'));
// the Aseprite AI Artist server: set ASEPRITE_AI_ARTIST to its package folder, or it runs through `npx`
export const ARTIST = process.env.ASEPRITE_AI_ARTIST || null;
