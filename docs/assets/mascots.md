# Mascots, signboards and buttons

The Codex CLI draws these with its built-in image tool. The character sheet came first, from a text prompt. Every other picture gets it as the reference image, so the six keep their faces and outfits.

```bash
codex exec -s workspace-write --skip-git-repo-check -i cast.png -- "<style> Image: <prompt>"
python3 scripts/readme-cutout.py <name>.png
```

`cast.png` is the sheet on its flat green ground. To draw a new picture, put `cast.webp` on `#00FF00` first.

Every picture is drawn on flat green. `scripts/readme-cutout.py` removes the green, adds a thin bone-white edge so the black ink stays visible on GitHub's dark theme, and writes the WebP here. It needs Pillow and NumPy.

Take each picture from `~/.codex/generated_images/<session id>/`. The log prints the session id. When several runs work at once, the copy that Codex makes can be the picture of another run.

Check who is in each picture. A role name alone sometimes drew the wrong character, so some prompts describe the character in full.

## Cast

| Mascot | Role | Look |
| --- | --- | --- |
| Dispatcher | triage | Woman, black pompadour, station cap, headset, ticket cards |
| Architect | design | Man, long black hair, pencil in the teeth, sleeveless white coat, blueprint roll |
| Inspector | design check | Older man, swept-back grey hair, long dark coat, magnifying glass |
| Builder | work | Woman, bleached hair, scar across the nose, mustard hard hat, giant wrench |
| Scientist | verify | Man, wild white hair, lab coat, violet test tube |
| Captain | you | Woman, black topknot with a white streak, terracotta greatcoat, stone seal |

## Style

Hand-inked late-1980s shonen battle manga colour page. Heroic adult anatomy: about eight heads tall, small head, huge shoulders, massive forearms, thick neck, every muscle carved with black ink. Women are as muscular and imposing as men, drawn as powerful athletes, never sexualised. Theatrical twisted poses with bent wrists and splayed fingers, foreshortened hands, fierce glare, heavy brows, sharp cheekbones, full lips, long lower lashes. Line art is the star: brush-pen contours that swell from hairline to very thick, dense cross-hatching, solid black shadow shapes on the face and folds, a few speed lines inside the forms. Flat print colour in at most five inks: terracotta #C15F3C, bone white, solid black, mustard, one cold violet shadow. Slight misregistration and coarse halftone dots like old print. Asymmetry and hand-made irregular lines. Avoid: chibi, cute faces, big sparkling eyes, soft airbrush shading, glow, bloom, lens flare, glossy 3D, gold filigree, cloud ornament, cherry blossom, lanterns, cluttered props, identical faces, symmetrical poster layout. All characters are original designs; do not copy any character from a published manga, anime or game. Everyone is an adult in proper work clothes. No logos, no signature, no watermark, no text except the text I name.
Background: perfectly flat solid pure green #00FF00 edge to edge, no gradient, no floor, no cast shadow, no texture, no halo. Green appears nowhere on the subject. The whole subject is inside the frame with a clear margin.

## Prompts

### cast

Character sheet, wide landscape. Six different original adults stand side by side, full body, clear gaps between them, each in a different dramatic twisted pose, different ages, faces, skin tones, hair and builds. No text. From left to right:
1 DISPATCHER, woman, brown skin, shaved sides and a tall black pompadour under a cocked terracotta station cap, headset, sleeves ripped off a station-master jacket, colossal arms, a fan of blank ticket cards between splayed fingers.
2 ARCHITECT, lean ripped man with long straight black hair, sharp cheekbones, a pencil clenched in the teeth, a sleeveless high-collar bone-white coat, a giant blueprint roll over the shoulders like a spear.
3 INSPECTOR, huge older man, square jaw, grey swept-back hair, small round black glasses, a long black coat stretched over a massive chest, holding a magnifying glass in front of one eye.
4 BUILDER, woman, the most muscular of all, short bleached hair, scar across the nose, mustard hard hat, tank top and heavy cargo trousers, gloves, flexing one enormous arm with a man-sized wrench on the shoulder.
5 SCIENTIST, tall man with dark skin, wild upswept white hair, open bone-white lab coat with rolled sleeves over a black shirt, gripping a test tube of violet liquid overhead, other hand over half his face with fingers spread.
6 CAPTAIN, woman about fifty, black hair with one white streak in a high topknot, heavy terracotta greatcoat hung on her shoulders over a black work suit, thick crossed forearms, a gigantic stone seal stamp in one fist.

### hero

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide 2:1 key visual. All SIX characters as one tight overlapping group, full of twisted poses, waist up, different heights and depths, fists and tools thrust at the viewer: Captain in the centre front swinging the stone seal toward us, Builder and Inspector big behind her, Dispatcher and Architect on the left, Scientist on the right. Across the lower third, in front of the group, a gigantic slanted hand-lettered battle manga logo in bone white with thick black outline and terracotta drop shape, spelled exactly "agent-skills" in lowercase with the hyphen. Below it a smaller black brush slab with bone letters spelled exactly "LOOP ENGINEERING". No other text. No face is covered by letters.

### heading-loop

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide title strip for a manga chapter, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals and lowercase in bone white with thick black outline and a hard black drop shape, like a battle manga logo, all on ONE line, perfectly legible, spelled exactly: "How the Loop works". No other text. At the left end the first character from the left on the sheet: a muscular WOMAN with deep brown skin, shaved temples, tall black pompadour, cocked terracotta station cap with one round brass badge, a black headset with a microphone, sleeveless terracotta jacket with ripped shoulders, white collar, black tie, bare colossal arms. Waist up, she throws a ticket card at the viewer. The character overlaps the slab end and never covers a letter.

### heading-install

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide title strip for a manga chapter, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals and lowercase in bone white with thick black outline and a hard black drop shape, like a battle manga logo, all on ONE line, perfectly legible, the single word Install, seven letters, with no full stop and no punctuation after it. No other text. At the right end the BUILDER, waist up, swings the huge wrench. The character overlaps the slab end and never covers a letter.

### heading-gates

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide title strip for a manga chapter, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals and lowercase in bone white with thick black outline and a hard black drop shape, like a battle manga logo, all on ONE line, perfectly legible, spelled exactly: "What keeps it safe". No other text. At the left end the INSPECTOR, waist up, holds one massive open palm out to say stop. The character overlaps the slab end and never covers a letter.

### heading-inside

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide title strip for a manga chapter, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals and lowercase in bone white with thick black outline and a hard black drop shape, like a battle manga logo, all on ONE line, perfectly legible, spelled exactly: "What is inside". No other text. At the right end the second character from the left on the sheet: a lean ripped MAN with very long straight BLACK hair, a pencil in his teeth, a sleeveless high-collar bone-white coat open over his bare chest and abs. Waist up, he rips open a blueprint roll with both hands. The character overlaps the slab end and never covers a letter.

### heading-faq

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Very wide title strip for a manga chapter, about 3.5:1; if the tool allows only 2:1, keep the strip in the middle and leave flat green above and below. One long jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals and lowercase in bone white with thick black outline and a hard black drop shape, like a battle manga logo, all on ONE line, perfectly legible, spelled exactly: "Questions". No other text. At the left end the fifth character from the left on the sheet: a young MAN with DARK BROWN skin, wild upswept white hair, bone-white lab coat with rolled sleeves over a black shirt, pens in the chest pocket. Waist up, one hand spread over his face, the violet test tube in the other, one eye glaring between the fingers. The character overlaps the slab end and never covers a letter.

### step-triage

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. The first character from the left on the sheet: a muscular WOMAN with deep brown skin, shaved temples, tall black pompadour, cocked terracotta station cap with one round brass badge, a black headset with a microphone, sleeveless terracotta jacket with ripped shoulders, white collar, black tie, bare colossal arms. She flings blank ticket cards at the viewer from splayed fingers, arm huge in the foreground, body twisted.

### step-design

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. The ARCHITECT slashes a line across an unrolled blueprint in the foreground with a giant pencil held like a sword, hair whipping.

### step-check

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. The INSPECTOR leans in and thrusts the magnifying glass at the viewer, his glaring eye enlarged in the lens, other fist crushing a blueprint.

### step-work

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. It is the fourth character on the sheet, a muscular WOMAN with a clearly female face: full red lips, long lashes, fine jaw, a diagonal scar across the nose, short bleached hair under a mustard hard hat, white tank top, mustard cargo trousers and gloves. She wrenches a huge steel bolt with both arms, teeth clenched, back and shoulder muscles bulging, a few hard ink sparks. Draw the subject smaller: the top 12% of the picture and a strip at both sides stay empty flat green, so nothing touches the top or side edges.

### step-verify

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. The fifth character from the left on the sheet: a young MAN with DARK BROWN skin, wild upswept white hair, bone-white lab coat with rolled sleeves over a black shirt, pens in the chest pocket. He bends backward in a twisted pose, points one long finger straight at the viewer and holds the violet test tube high in the other hand.

### step-merge

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours of the characters named here. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs or knees, filling the frame, extreme foreshortening toward the viewer. The other five do not appear. No text. The CAPTAIN slams the gigantic stone seal down toward the viewer, coat flying, fierce triumphant grin, a few hard ink impact lines close to the stone.

### scene-start

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs, filling the frame, extreme foreshortening toward the viewer. No other character. No text. It is the sixth character on the sheet, the CAPTAIN: a muscular WOMAN about fifty, black topknot with one white streak, terracotta greatcoat on her shoulders over a black work suit. She thrusts one arm straight at the viewer, pointing, mouth open in a commanding shout, the coat flying behind her.

### scene-review

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours. Draw visible irises and pupils. Square 1:1. Exactly ONE character, cropped at the thighs, filling the frame, extreme foreshortening toward the viewer. No other character. No text. It is the sixth character on the sheet, the CAPTAIN: a muscular WOMAN about fifty, black topknot with one white streak, terracotta greatcoat on her shoulders over a black work suit. She holds an unrolled blueprint stretched between both huge fists at chest height and glares over it straight at the viewer, one eyebrow raised. Draw the subject smaller: the top 12% of the picture and a strip at both sides stay empty flat green, so nothing touches the top or side edges.

### scene-next

The attached image shows only the ink line and print colours to keep; draw none of its people. Square 1:1. One heavy black steam locomotive charges straight at the viewer in extreme low-angle foreshortening, terracotta cowcatcher, mustard headlamp, riveted boiler, hard-edged ink smoke in solid black and bone shapes thrown back, a few speed lines. No people, no text, no numbers. Draw the subject smaller: the top 12% of the picture and a strip at both sides stay empty flat green, so nothing touches the top or side edges.

### button-install

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours. Draw visible irises and pupils. A game-menu button, about 3.5:1; if the tool allows only 2:1, keep it in the middle and leave flat green above and below. One jagged torn slab of solid terracotta with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals in bone white with thick black outline and a hard black drop shape, on ONE line, spelled exactly: "INSTALL", no punctuation. No other text, no face, no whole person. At the right end one mustard-gloved fist grips an upright steel wrench, cut at the forearm. It never covers a letter.

### button-loop

The attached image is the character sheet. Keep faces, hair, skin tones, builds, outfits, ink line and print colours. Draw visible irises and pupils. A game-menu button, about 3.5:1; if the tool allows only 2:1, keep it in the middle and leave flat green above and below. One jagged torn slab of solid mustard with a thick black brush edge, slightly slanted. On it, huge hand-lettered heavy slanted capitals in bone white with thick black outline and a hard black drop shape, on ONE line, spelled exactly: "SEE THE LOOP", no punctuation. No other text, no face, no whole person. At the right end one huge bare hand holds a round magnifying glass, cut at the forearm. It never covers a letter.
