# How the nine AI-generated wallpapers were made

Written 2026-12-22 so the pictures can be regenerated and so anyone can check what went into them. The licence
summary is in [`CREDITS.md`](../CREDITS.md). (`scripts/make-wallpapers.py` is a different thing: it draws only the four
"bloom" wallpapers.)

## Models (all Apache-2.0, checked 2026-12-22)

They are the three files the Fugue template `flux2-klein-4b` pins by sha256. No FLUX dev or other non-commercial weights were used.

| Role | File | Licence | Basis |
| --- | --- | --- | --- |
| Diffusion model | `flux-2-klein-4b-fp8.safetensors` (sha256 `97ed34fe...c0ccb6`), black-forest-labs/FLUX.2-klein-4b-fp8 @ `5b4408e5` | Apache-2.0 | Hugging Face `cardData.license` of the fp8 repo and of its bf16 parent FLUX.2-klein-4B, and the parent's `LICENSE.md` |
| Text encoder | `Qwen3-4B-Q8_0.gguf` (sha256 `8c2f07f2...473300`), Qwen/Qwen3-4B-GGUF @ `bc640142` | Apache-2.0 | Hugging Face `cardData.license` |
| VAE | `flux2-vae.safetensors` (sha256 `d64f3a68...f9c4b5`) | Apache-2.0 | The template downloads it from Comfy-Org/Flux-2-Dev, whose own tag is non-commercial because that repo also hosts FLUX dev. It was compared with `vae/diffusion_pytorch_model.safetensors` of the Apache-2.0 repo black-forest-labs/FLUX.2-klein-4B @ `e7b7dc27`: the same 251 tensor names, values equal up to bf16 rounding (largest relative difference 0.38 %). So the VAE used is the Apache-2.0 klein one. |

## Method

- Tool: Fugue, the author's own image app (a build of 2026-12-17, commit 24aae736), on an RTX 3090, from its command line with no window. The graph is the `flux2-klein-4b` template's, unchanged: Load Models, Text Encode, Empty Latent, Sampler, VAE Decode, Save Image. Only the prompt, the seed, the width and height and the file name were set.
- Sampler: 4 steps, guidance (cfg) 1, the template's values for this distilled model; the sampler and scheduler are the engine's defaults (the template sets none). One image per run.
- Size: generated at 1920x1088 (a multiple of 16), cropped 4 px top and bottom to 1920x1080, metadata stripped, JPEG quality 88, 4:2:0, progressive. No upscaling, sharpening or added grain.
- Seed: candidate N used seed 100+N (the seed is in each entry below).
- **No negative prompts exist**: the graph has no negative conditioning (a distilled model at cfg 1 ignores one). The aims "no text, logos, people, flowers or brand imagery, no artist named" were met by the wording of the prompts and by looking at every picture; none shows any of these.
- The pictures were chosen by the author from 16 candidates; the other seven are not in this repo.

## The nine

### `themes/omadows/backgrounds/3-blue-silk.jpg`

- Candidate name while generating: `01-blue-silk`; seed 101; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Long silky ribbons of luminous azure blue satin flowing diagonally across a deep navy background, smooth folds with soft glowing highlights, layered translucent glass sheets, gentle depth of field with blurred ribbons in the foreground, fine film grain, calm and premium, large quiet dark area on the left, cinematic soft lighting, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/4-teal-glass.jpg`

- Candidate name while generating: `02-teal-glass`; seed 102; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Layered translucent glass panes in teal and cyan overlapping at slight angles, soft light refracting through the glass, smooth gradients, subtle reflections, shallow depth of field, fine grain, serene and minimal, dark deep teal background, calm empty space in the centre and left, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/5-violet-aurora.jpg`

- Candidate name while generating: `03-violet-aurora`; seed 103; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Flowing silky ribbons of violet and indigo light drifting across a near-black purple background, soft luminous gradients, glass-like layered curves, velvety shadows, subtle bokeh, fine grain, calm and elegant, quiet dark region on the left, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/6-graphite-satin.jpg`

- Candidate name while generating: `05-graphite-satin`; seed 105; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Dark graphite and charcoal satin folds flowing in long smooth curves, a single thin cool blue-white rim light on the edges, matte glass layers, deep shadows, subtle depth of field, fine grain, minimal and premium, large quiet dark area, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/7-cyan-ribbons.jpg`

- Candidate name while generating: `07-cyan-ribbons`; seed 107; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Thin glowing ribbons of bright cyan and sapphire blue sweeping in elegant curves over a dark midnight blue background, soft light trails, silky smooth surfaces, blurred foreground ribbons for depth, fine grain, calm and premium, quiet dark area on the right, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/8-amber-ember.jpg`

- Candidate name while generating: `11-amber-ember`; seed 111; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. A single smooth ribbon of glowing amber and burnt orange silk sweeping through a deep black-brown background, soft warm light reflections, glassy layered curves, shallow depth of field with blurred foreground, fine grain, moody, calm and premium, large quiet dark area, pure abstract composition.
- Negative prompt: none.

### `themes/omadows/backgrounds/9-emerald-night.jpg`

- Candidate name while generating: `14-emerald-night`; seed 114; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Deep emerald and teal green silky waves and glass layers flowing across a very dark green-black background, soft luminous highlights, smooth gradients, depth of field, fine grain, calm and premium, large quiet dark area on the right, pure abstract composition.
- Negative prompt: none.

### `themes/omadows-light/backgrounds/3-sky-mist.jpg`

- Candidate name while generating: `06-sky-mist-light`; seed 106; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. A bright airy light composition: pale white and soft sky blue translucent glass layers and silky ribbons with gentle shadows, luminous haze, smooth gradients, depth of field, fine grain, calm and clean, wide quiet near-white area, pure abstract composition.
- Negative prompt: none.

### `themes/omadows-light/backgrounds/4-sand-silk.jpg`

- Candidate name while generating: `13-sand-silk-light`; seed 113; 4 steps, guidance (cfg) 1; 1920x1088 native, cropped to 1920x1080.
- Prompt: Abstract wallpaper art. Warm light cream, sand and pale champagne silk folds flowing softly across the frame, subtle golden highlights, translucent layers, gentle shadows, depth of field, fine grain, serene and premium, wide quiet bright area, pure abstract composition.
- Negative prompt: none.
