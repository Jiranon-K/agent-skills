# Mascots and signboards

The Codex CLI draws these with its built-in image tool. `cast.webp` came first, from a text prompt. Every other picture gets it as the reference image, so the six keep their faces and outfits.

```bash
codex exec -s workspace-write --skip-git-repo-check -i docs/assets/cast.webp -- "<style> Image: <prompt>"
```

Take each picture from `~/.codex/generated_images/<session id>/`. The log prints the session id. When several runs work at once, the copy that Codex makes can be the picture of another run.

## Cast

| Mascot | Role | Look |
| --- | --- | --- |
| Dispatcher | triage | Red cap, headset, tickets |
| Architect | design | Pencil behind the ear, rolled blueprints |
| Inspector | design check | Round glasses, long grey coat, magnifying glass |
| Builder | work | Yellow hard hat, happi coat, wrench |
| Scientist | verify | Long ash hair, lab coat, test tube, clipboard |
| Captain | you | Hair bun with a gold pin, dark robe, red seal stamp |

## Style

The attached image is the character sheet. Keep the same six characters, faces, hair, outfits, props, line art, cel shading and chibi-leaning proportions exactly. From left to right they are: Dispatcher (red cap, headset, tickets), Architect (pencil, rolled blueprints), Inspector (round glasses, long grey coat, magnifying glass), Builder (yellow hard hat, happi coat, wrench), Scientist (long ash hair, lab coat, test tube, clipboard), Captain (hair bun with gold pin, dark robe, big red seal stamp). All are adults in fully covering work outfits. Polished 2D anime key art, modern Japanese and Chinese game style. Palette: terracotta #C15F3C, cream #F4F3EE, warm grey, warm near-black ink, small touches of muted teal and gold. No logos, no watermark, no text other than the text I name.

## Prompts

### hero

Very wide cinematic banner, 2:1 if the tool allows; otherwise the widest landscape it allows. A lively anime railway-station workshop at golden hour, blending a Japanese station with a Chinese tea-house roofline, red lanterns, wooden beams, a circular train track that loops around the scene with a tiny cute locomotive carrying ticket cards. All six characters are working together along the loop: the Dispatcher sorts tickets, the Architect unrolls a blueprint, the Inspector examines it, the Builder tightens a machine, the Scientist checks a test tube, the Captain raises the seal stamp proudly at the front. High above them hangs a grand carved signboard with large cream lettering spelled exactly "agent-skills" and under it a smaller plaque spelled exactly "LOOP ENGINEERING". No other text. Rich detail, warm light, festive and grand.

### heading-loop

Very wide banner, 3:1 if the tool allows; otherwise the widest landscape it allows with everything important inside the middle horizontal third and plain cream above and below. A long hand-painted hanging wooden shop signboard in terracotta with gold trim and small paper lanterns fills the width. On it, large elegant cream serif lettering spelled exactly: "How the Loop works". No other text. The Dispatcher leans in from the left edge waving a ticket, and a tiny locomotive on a small round track sits at the right edge.

### heading-install

Very wide banner, 3:1 if the tool allows; otherwise the widest landscape it allows with everything important inside the middle horizontal third and plain cream above and below. A long hand-painted hanging wooden shop signboard in terracotta with gold trim and small paper lanterns fills the width. On it, large elegant cream serif lettering spelled exactly: "Install". No other text. The Builder stands at the right edge with the wrench on the shoulder, and an open toolbox sits at the left edge.

### heading-gates

Very wide banner, 3:1 if the tool allows; otherwise the widest landscape it allows with everything important inside the middle horizontal third and plain cream above and below. A long hand-painted hanging wooden shop signboard in terracotta with gold trim and small paper lanterns fills the width. On it, large elegant cream serif lettering spelled exactly: "What keeps it safe". No other text. The Inspector at the left edge looks through the magnifying glass, and the Captain at the right edge holds the seal stamp beside a big brass padlock.

### heading-inside

Very wide banner, 3:1 if the tool allows; otherwise the widest landscape it allows with everything important inside the middle horizontal third and plain cream above and below. A long hand-painted hanging wooden shop signboard in terracotta with gold trim and small paper lanterns fills the width. On it, large elegant cream serif lettering spelled exactly: "What is inside". No other text. The Architect at the right edge opens a wooden medicine-cabinet chest of small drawers with scrolls and tools coming out.

### heading-faq

Very wide banner, 3:1 if the tool allows; otherwise the widest landscape it allows with everything important inside the middle horizontal third and plain cream above and below. A long hand-painted hanging wooden shop signboard in terracotta with gold trim and small paper lanterns fills the width. On it, large elegant cream serif lettering spelled exactly: "Questions". No other text. The Scientist at the left edge tilts the head with a curious finger on the chin, and a steaming tea set sits at the right edge.

### step-triage

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Dispatcher at a wooden station counter sorts blank ticket cards into two trays.

### step-design

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Architect at a drafting table draws a blueprint with a tiny paper model house on it.

### step-check

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Inspector studies an unrolled blueprint through the magnifying glass, one eyebrow raised.

### step-work

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Builder tightens a bolt on a cute small steam engine with the wrench, sparks flying.

### step-verify

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Scientist holds a glowing teal test tube next to the small steam engine and ticks a box on a clipboard.

### step-merge

Square 1:1 illustration, one clear focal action, simple cream background with a few soft props, no text at all. Exactly ONE character is in the picture; the other five from the sheet must not appear, not even in the background. The Captain presses the big red seal stamp down on a scroll with a satisfied smile, a small burst of gold light.
