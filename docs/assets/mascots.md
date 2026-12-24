# How the pictures are made

The Codex CLI draws them with its built-in image tool. The character sheet came first. Every other picture gets it as the reference image, so the six keep their faces and outfits.

```bash
codex exec -s workspace-write --skip-git-repo-check -i cast.png -- "<style> Image: <prompt>"
python3 scripts/readme-cutout.py <name>.png
python3 scripts/readme-art.py --fonts <folder>
```

- Every picture is drawn on flat green. `readme-cutout.py` makes the green transparent and adds a thin white edge, so the dark lines stay visible on GitHub's dark theme. It needs Pillow and NumPy.
- `readme-art.py` draws `flow.webp` in code, so every command name is spelled right, and sets the crew on top. The folder holds two open fonts, `MPLUSRounded1c-Black.ttf` and `JetBrainsMono-ExtraBold.ttf`.
- `cast.png` is the sheet on its flat green ground. To draw a new picture, put `cast.webp` on `#00FF00` first.
- Take each picture from `~/.codex/generated_images/<session id>/`. The log prints the session id. When several runs work at once, the copy that Codex makes can be the picture of another run.
- Describe the character in full, not by role name alone. A role name sometimes drew the wrong person.

## Cast

| Mascot | Role | Look |
| --- | --- | --- |
| Dispatcher | triage | Orange bob, headphones, sky-blue hoodie, index cards |
| Architect | design | Navy hair, pencil behind the ear, beige cardigan, blueprints |
| Inspector | design check | Long black hair, round glasses, white lab coat, magnifying glass |
| Builder | work | Blond hair, goggles, mint hoodie, stickered laptop, tool belt |
| Scientist | verify | Lilac braid, goggles, oversized lab coat with ink spots, flask |
| Captain | you | Ash-brown hair, loose tie, sky-blue coat on the shoulders, coffee, rubber stamp |

## Style

Beautiful modern Japanese anime illustration, the quality of a light-novel cover or a top TV-anime key visual, cute and warm. Young adults in their twenties, about six and a half heads tall, not chibi. Fine clean tapered line art in dark plum-brown rather than black, lively confident strokes, carefully drawn hair strands and cloth folds. Crisp two-step cel shading with one soft secondary light, clear large expressive eyes each drawn differently, small natural smiles, varied face shapes. Natural hands with five fingers. Clothes are real and specific: wrinkled lab coats with small sky-blue and butter-yellow ink spots, never red or pink ones, hoodies, headphones, lanyards, goggles, rolled sleeves, sneakers. Fresh palette: milk white, soft sky blue #8CC8E8, mint #9ED9C3, warm coral #F08A70, butter yellow #F7D774, dark plum-brown lines. Quirky hand-made details such as sticky notes, tape, a crooked badge. Everyone is modestly dressed. Avoid: airbrushed plastic skin, glossy 3D look, bloom, lens flare, glitter, random floating particles, gold ornament, meaningless props, identical faces, symmetrical poster layout, fake letters. All characters are original; do not copy any published character. No logos, no signature, no watermark, no text except the text I name.
Background: perfectly flat solid pure green #00FF00 edge to edge, no gradient, no floor, no cast shadow, no texture, no halo. Green like that appears nowhere on the subject; plants and liquids are mint-blue or coral. The whole subject is inside the frame with a clear empty margin at the top and both sides.

## Prompts

### cast, first draft

Character sheet, wide landscape. Six different original young adults stand side by side, full body, clear gaps between them, relaxed individual poses, each clearly different in hair, face, height and outfit. No text. From left to right:
1 DISPATCHER, woman, short coral-orange bob with a cowlick, big headphones with a microphone around her head, oversized sky-blue hoodie under an open short lab coat, shorts over black tights, sneakers, a stack of blank index cards in her hands, cheerful open smile.
2 ARCHITECT, man, soft messy dark navy hair, a pencil behind his ear, beige knit cardigan over a white shirt, rolled blueprint tubes under one arm and a tablet in the other, calm dreamy smile.
3 INSPECTOR, woman, long straight black hair with straight bangs, large round glasses, long neat white lab coat over a dark turtleneck and long skirt, holding a magnifying glass, serious but cute raised eyebrow.
4 BUILDER, man, fluffy blond hair, lab goggles pushed up on his forehead, mint programmer hoodie with rolled sleeves, a tool belt with a soldering iron, an open laptop covered in plain colored stickers held on one arm, big grin with one fang.
5 SCIENTIST, woman, long wavy pale lilac hair in a loose side braid, safety goggles on her head, oversized wrinkled lab coat with coral stains and sleeves past her wrists, bubbling conical flask with coral liquid raised with delight, sparkling curious eyes.
6 CAPTAIN, man, slightly older, short ash-brown hair, light stubble, white shirt with loosened tie under a sky-blue lab coat worn like a cape on his shoulders, a coffee mug in one hand and a big round rubber stamp in the other, kind confident smile.

### cast

Redraw the attached character sheet with the same six people, faces, poses, outfits and quality, full body with a clear empty margin on every side. Only change this: remove every red, pink or coral stain from all clothes and the towel; a few small round sky-blue and butter-yellow ink spots replace them on the lilac-haired woman's coat only. The magnifier lens and the goggles are clear white glass. No text.

### hero

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Very wide 2:1 key visual, the cover of a feel-good anime about a chaotic programmers' science lab. All SIX people crowd around one long messy lab bench, waist up, reacting to an experiment that just worked: in the middle the SCIENTIST lifts a flask that puffs out one big round coral-and-white smoke ring, the BUILDER next to her types on his stickered laptop wired to the glassware and cheers, the DISPATCHER leans in from the left with index cards flying, the ARCHITECT behind her holds up a blueprint, the INSPECTOR peers through the magnifying glass at the smoke ring, the CAPTAIN at the right laughs with his coffee mug and the rubber stamp. On the bench: flasks with sky-blue, coral and yellow liquid, coiled glass tubes, cables, a small round robot, a potted plant with blue leaves, sticky notes. Across the front of the bench hangs a long hand-painted paper banner with huge chunky rounded letters in milk white with plum-brown outline on sky blue, spelled exactly "agent-skills" in lowercase with the hyphen; a small yellow tape label below it reads exactly "Loop Engineering". No other text. No letter and no face is covered.

### heading-loop

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Very wide title strip, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long strip of sky-blue paper with a slightly torn edge, held with two pieces of striped masking tape, tilted a little. On it big chunky rounded hand-drawn letters in milk white with a dark plum-brown outline and a flat plum drop shape, on ONE line, perfectly legible, spelled exactly: "How the Loop works", with no other punctuation. No other text. At the left end the DISPATCHER (first from the left: woman, short coral-orange bob with a cowlick, headphones with a microphone, sky-blue hoodie under a short open lab coat), waist up, waves an index card. The person overlaps the end of the strip and never covers a letter.

### heading-install

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Very wide title strip, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long strip of mint paper with a slightly torn edge, held with two pieces of striped masking tape, tilted a little. On it big chunky rounded hand-drawn letters in milk white with a dark plum-brown outline and a flat plum drop shape, on ONE line, perfectly legible, spelled exactly: "Install", with no other punctuation. No other text. At the right end the BUILDER (fourth: man, fluffy blond hair, lab goggles on his forehead, mint hoodie, tool belt), waist up, holds up a chunky plug and cable with a big grin. The person overlaps the end of the strip and never covers a letter.

### heading-safe

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Very wide title strip, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long strip of coral paper with a slightly torn edge, held with two pieces of striped masking tape, tilted a little. On it big chunky rounded hand-drawn letters in milk white with a dark plum-brown outline and a flat plum drop shape, on ONE line, perfectly legible, spelled exactly: "What keeps it safe", with no other punctuation. No other text. At the left end the INSPECTOR (third: woman, long straight black hair with bangs, round glasses, long white lab coat over a dark turtleneck), waist up, looks through the magnifying glass. The person overlaps the end of the strip and never covers a letter.

### heading-inside

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Very wide title strip, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long strip of butter-yellow paper with a slightly torn edge, held with two pieces of striped masking tape, tilted a little. On it big chunky rounded hand-drawn letters in milk white with a dark plum-brown outline and a flat plum drop shape, on ONE line, perfectly legible, spelled exactly: "What is inside", with no other punctuation. No other text. At the right end the ARCHITECT (second: man, messy dark navy hair, pencil behind the ear, beige knit cardigan over a white shirt), waist up, lifts the lid of a cardboard box and peeks in. The person overlaps the end of the strip and never covers a letter.

### button-install

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. A pill-shaped game-menu button, about 3.5:1; if the tool allows only 2:1, keep it in the middle and leave flat green above and below. Solid coral rounded button with a plum-brown outline and a thick darker lower edge like a real key cap. On it big chunky rounded letters in milk white with plum-brown outline, on ONE line, spelled exactly: "Install", no punctuation. No other text, no person. A small round-bottom flask with sky-blue liquid stands at the right end. It never covers a letter.

### button-loop

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. A pill-shaped game-menu button, about 3.5:1; if the tool allows only 2:1, keep it in the middle and leave flat green above and below. Solid sky-blue rounded button with a plum-brown outline and a thick darker lower edge like a real key cap. On it big chunky rounded letters in milk white with plum-brown outline, on ONE line, spelled exactly: "See the Loop", no punctuation. No other text, no person. A small round white robot with a happy face peeks over the right end. It never covers a letter.

### step-triage

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the DISPATCHER (first from the left: woman, short coral-orange bob with a cowlick, headphones with a microphone, sky-blue hoodie under a short open lab coat). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. She sorts a fan of blank index cards into two colored trays, one card held between her teeth, busy and cheerful.

### step-design

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the ARCHITECT (second: man, messy dark navy hair, pencil behind the ear, beige knit cardigan over a white shirt). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He draws a glowing idea on a big blueprint on the desk with a pencil, a tiny paper model of a machine beside it, absorbed smile.

### step-check

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the INSPECTOR (third: woman, long straight black hair with bangs, round glasses, long white lab coat over a dark turtleneck). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. She leans close with the magnifying glass, one eye big in the lens, a red pencil in the other hand, holding a blueprint covered with blank sticky notes.

### step-work

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the BUILDER (fourth: man, fluffy blond hair, lab goggles on his forehead, mint hoodie, tool belt). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He solders a small round robot with one hand and types on his stickered laptop with the other, goggles over his eyes, tongue out in concentration, a small puff of smoke.

### step-verify

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the SCIENTIST (fifth: woman, long wavy pale lilac hair in a side braid, goggles on her head, oversized lab coat with a few sky-blue and yellow ink spots). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. She pours sky-blue liquid from a test tube into a flask that puffs a round white cloud, thrilled open smile, a clipboard with three plain check marks under her arm.

### step-merge

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the CAPTAIN (sixth: man, short ash-brown hair, light stubble, white shirt with a loose striped tie, sky-blue lab coat on his shoulders). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He presses the big round rubber stamp down toward the viewer with a warm wink, coffee mug in the other hand.

### scene-start

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the CAPTAIN (sixth: man, short ash-brown hair, light stubble, white shirt with a loose striped tie, sky-blue lab coat on his shoulders). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He presses one big round coral push button on a small desk console with his palm and points forward with the other hand, excited grin.

### scene-review

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the CAPTAIN (sixth: man, short ash-brown hair, light stubble, white shirt with a loose striped tie, sky-blue lab coat on his shoulders). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He reads an unrolled blueprint held in both hands, a pencil in his mouth, thoughtful raised eyebrow.

### scene-next

Keep only the line art and colors of the attached image; draw none of its people. Square 1:1. One small round white lab robot with a happy screen face runs on a hamster-like glass wheel made of coiled lab tubes with sky-blue liquid flowing around it. No people, no text.

### safe-verdict

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the SCIENTIST (fifth: woman, long wavy pale lilac hair in a side braid, goggles on her head, oversized lab coat with a few sky-blue and yellow ink spots). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. She proudly sticks one big round sticker with a plain check mark on a single sealed glass jar that holds a tiny glowing blue cube.

### safe-design

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly TWO people, waist up: the ARCHITECT (second: man, messy dark navy hair, pencil behind the ear, beige knit cardigan over a white shirt) shyly offers his blueprint, and the INSPECTOR (third: woman, long straight black hair with bangs, round glasses, long white lab coat over a dark turtleneck) takes it from him and studies it with a strict cute look. Nobody else. No text.

### safe-merge

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the CAPTAIN (sixth: man, short ash-brown hair, light stubble, white shirt with a loose striped tie, sky-blue lab coat on his shoulders). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. He holds up one big old brass key with a calm smile, standing in front of a small round vault door.

### safe-secret

The attached image is the character sheet. Keep the exact faces, hair, outfits, line art and colors of the people named here. Square 1:1. Exactly ONE person: the DISPATCHER (first from the left: woman, short coral-orange bob with a cowlick, headphones with a microphone, sky-blue hoodie under a short open lab coat). Waist up, dynamic and full of life, hands and props large and clear. Nobody else. No text. She hugs a small locked treasure chest to her chest with one finger on her lips, winking.

### inside-skills

Keep only the line art and colors of the attached image; draw none of its people. Square 1:1, one cute object group with a clear silhouette. No people, no text, no letters. A wobbly stack of thick colorful lab handbooks with bookmarks and sticky notes, a pair of goggles on top and a small flask beside it.

### inside-agents

Keep only the line art and colors of the attached image; draw none of its people. Square 1:1, one cute object group with a clear silhouette. No people, no text, no letters. Five small round lab robots in a happy bunch, each with a different tool and color: wrench, magnifying glass, paint brush, shield, pencil.

### inside-loop

Keep only the line art and colors of the attached image; draw none of its people. Square 1:1, one cute object group with a clear silhouette. No people, no text, no letters. A desktop experiment machine: a glass tube bent into one big loop with sky-blue liquid and tiny index cards riding around it, valves, a gauge and a small lever.

### inside-plugins

Keep only the line art and colors of the attached image; draw none of its people. Square 1:1, one cute object group with a clear silhouette. No people, no text, no letters. A power strip shaped like a smiling cat with several chunky colorful plugs and cables, one plug being hugged by a tiny robot.
