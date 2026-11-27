# 21 件美术资产实际生产提示词

生产日期：2026-11-28。全部使用内置 imagegen 逐件生成。角色正面与木屋定型后，其他资产引用已生成样本保持一致。

原概念图位于上一份施工交接包的 reference/island_concept.png；角色方向使用本包 hero_down 和已生成侧面、背面作为身份参考。以下保留实际提示词；提示中的目标尺寸以 data/asset_manifest.json 的实际输出尺寸为准。

## hero_down

文件：assets/characters/hero_down.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Production asset for a cute hand-painted 2D tropical island survival game. Use the provided concept image ONLY for style, colors, soft painted rendering, and orthographic oblique top-down camera (can see top and front). Do not reproduce its scene or UI. Clean rounded silhouette, restrained detail readable when small, subtle warm outlines not thick black outlines, soft upper-left illumination. No photorealism, no plastic 3D, no pixel art. Render only the specified isolated subject with TRUE transparent alpha background; no ground, no base/platform, no cast ground shadow, no checkerboard painted in image, no label, lettering, logo, watermark, frame or additional objects. Full silhouette and ample clear margin.
Subject: ONE full-body three-head-tall chibi adult island adventurer facing straight toward the BOTTOM of the screen (front view from a mildly elevated camera). Friendly focused neutral expression, large brown eyes, short tousled dark brown hair, pale wheat straw hat with a plain brown hatband, short-sleeved moss-green shirt, cream trousers with rolled cuffs, simple brown shoes, a small tan backpack with visible straps. This is the original character from the reference, but hands hang relaxed and EMPTY: no axe or food. Stout cute limbs, anatomically coherent hands and feet, simple details. Canvas target 512x512 square. Figure centered horizontally, hat top around 10% from top, feet soles on the horizontal baseline at 87.5% of image height; foot contact center x50%. Entire hat and hands inside frame, transparent space below feet. One standing pose only, not a sprite sheet. Do not add grass, floor, ellipse shadow or a prop.

## hero_up

文件：assets/characters/hero_up.png

实际尺寸：1254 × 1254。

Use case: identity-preserve. Create ONE new directional standing sprite of the EXACT SAME character in the provided reference hero_down image, for the same cute hand-painted 2D island survival game. Keep the same dark-brown hair, expressive friendly face where visible, straw hat and plain brown band, green short-sleeved button shirt with cream turned-up sleeve edge, brown belt, cream rolled trousers, brown shoes, tan small backpack with same brown straps and gold buckles. Same head/body proportions, same limb thickness, same clothing details and painterly texture. Fixed mildly elevated orthographic camera, not a perspective portrait. One full-body relaxed idle pose, hands empty. Same soft world upper-left light for every direction, no cast ground shadow or floor. Genuine transparent background, no checkerboard/white field, no words/numbers/UI/frames/extras. Square canvas, same visible character height and margins as reference: hat top approx5.5% height, soles baseline approx93% height, foot-contact midpoint on50%x. Entire silhouette uncut, feet naturally on same baseline. Do not create a sheet or multiple poses. Retain all transparent padding.
Requested direction: back view facing straight toward TOP of screen, head and torso pointing fully away from viewer. NO face or eyes visible, no turning over shoulder. Show straw hat from back and some top, same short brown hair at back of neck, the matching small tan backpack centered on back with simple flap and two front buckles, arms relaxed at sides. Keep same scale as front view and the same neutral standing stance.

## hero_left

文件：assets/characters/hero_left.png

实际尺寸：1254 × 1254。

Use case: identity-preserve. Create ONE new directional standing sprite of the EXACT SAME character in the provided reference hero_down image, for the same cute hand-painted 2D island survival game. Keep the same dark-brown hair, expressive friendly face where visible, straw hat and plain brown band, green short-sleeved button shirt with cream turned-up sleeve edge, brown belt, cream rolled trousers, brown shoes, tan small backpack with same brown straps and gold buckles. Same head/body proportions, same limb thickness, same clothing details and painterly texture. Fixed mildly elevated orthographic camera, not a perspective portrait. One full-body relaxed idle pose, hands empty. Same soft world upper-left light for every direction, no cast ground shadow or floor. Genuine transparent background, no checkerboard/white field, no words/numbers/UI/frames/extras. Square canvas, same visible character height and margins as reference: hat top approx5.5% height, soles baseline approx93% height, foot-contact midpoint on50%x. Entire silhouette uncut, feet naturally on same baseline. Do not create a sheet or multiple poses. Retain all transparent padding.
Requested direction: character faces exactly LEFT of screen in a clean side-view standing pose viewed from the same mildly elevated game camera. Nose points left, visible left-facing profile, hat top visible. Backpack projects modestly to screen RIGHT on the character's back. Feet face left, arms relaxed and empty. Same clothes and body proportions. No diagonal 3/4 frontal turn toward viewer, no duplicate body or limbs.

## hero_right

文件：assets/characters/hero_right.png

实际尺寸：1254 × 1254。

Use case: identity-preserve. Create ONE right-facing idle game sprite of the EXACT SAME cute 3-head-tall island adventurer in these references. Image1 is original front identity, image2 defines exact profile height/outfit/backpack style, image3 defines backpack rear. Preserve the strawhat with brown band, tousled short darkbrown hair, green short-sleeved shirt withcreamcuffs, brownbelt, cream rolledtrousers, brownshoes, small tan backpack and goldbuckles. The character faces exactly RIGHT of screen: noseandtoes point right, clean right-facing profile with onlyonevisibleeye, backandbackpack to screenLEFT. Same mildly elevated orthographic2D camera, samepaintedtexture, restrained outlines, same visiblebodyheight andhatshape asimage2. Neutralstanding, armsrelaxed, handsEMPTY, no tools/props. Repaint for soft illumination still from WORLD UPPER LEFT, do NOT simply mirror lighting. True transparent background and no groundcastshadow, floor, scenery, halo, labels, UI orcheckerboard. Squarecanvas. Match images1–3 framing: hattopabout5.5%height, feetbaseline93%height, footcontactcenterx50%. Fulluncropped hat/hand/boot silhouette,transparent margins. ONE pose only, no sprite sheet. Do not changeproportions.

## terrain_grass

文件：assets/terrain/terrain_grass.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: seamless repeating 2D game grass ground texture, asset ID terrain_grass. Create ONE square texture only, intended source 256 x 256 pixels and runtime 64 x 64 per tile. Reference image is ONLY the warm hand-painted art direction of the Q-style island game, NOT its composition. The entire square must be an opaque, flat, low-contrast light grass-green surface centered on color #83A95A, with very small sparse understated grass-stroke texture and subtle smoothly blended mottles. Even coverage, extremely restrained contrast, no central composition. Seamless tileable left/right and top/bottom boundaries; retain same tone right up to every edge, no border or vignette. No grass clumps, trees, plants as objects, flowers, stones, footprints, paths, terrain thickness, shadows, perspective, characters, UI, text, logos, watermark. This is a ground material, not a patch of turf or a scene. Match soft painterly quality but remain quiet behind readable gameplay objects.

## terrain_sand

文件：assets/terrain/terrain_sand.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: seamless repeating 2D material texture for a cute hand-painted island survival game. Create ONE square texture only, target source 256x256 pixels and runtime 64x64 per tile. Reference 1 is overall game's warm painterly art direction only; reference 2 is the approved grass ground material, match its low contrast, quiet micro-detail and even full-canvas coverage but change material. Entire canvas opaque and flat; no ground thickness, perspective, central composition, border, vignette, scenery, objects, characters, shadows, UI, letters, logos or watermark. Seamless LEFT/RIGHT and TOP/BOTTOM edges, same tone at all boundaries. Primary request: clean tropical beach sand, warm pale cream-yellow close to #E9D49D. Restrained tiny sand grain flecks and barely perceptible soft natural mottling. Very low contrast and even texture across frame. No waves, coastline, shells, pebbles, crabs, footprints, dunes, sandcastle, puddle or central indentation. This is one quiet reusable SAND SURFACE, not a sandy island.

## terrain_water

文件：assets/terrain/terrain_water.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: seamless repeating 2D material texture for a cute hand-painted island survival game. Create ONE square texture only, target source 256x256 pixels and runtime 64x64 per tile. Reference 1 is overall game's warm painterly art direction only; reference 2 is the approved grass ground material, match its low contrast, quiet micro-detail and even full-canvas coverage but change material. Entire canvas opaque and flat; no ground thickness, perspective, central composition, border, vignette, scenery, objects, characters, shadows, UI, letters, logos or watermark. Seamless LEFT/RIGHT and TOP/BOTTOM edges, same tone at all boundaries. Primary request: quiet tropical shallow sea surface, pastel turquoise primarily #54C5C7 with only minimal soft variation gently toward #318FA2. Extremely subtle rounded painterly color mottling, no large gradients or bright highlights. No wave lines, foam, caustic grids, fish, coral, rocks, reflections, horizon, shoreline, glitter or big ripples. Engine will draw animated waves separately; keep this texture nearly flat and calm.

## node_tree

文件：assets/nodes/node_tree.png

实际尺寸：1024 × 1536。

Use case: stylized-concept. Asset type: single reusable world-resource sprite for the same cute Q-style 2D island game. References: image 1 is art style and camera; image 2 is approved protagonist for painterly softness and outline density, image 3 is approved hut for material shading. Do not reproduce the people, hut or scene. Fixed orthographic top-down oblique view: visible top and front, no vanishing points. Soft light consistently from world upper left. Warm hand-painted game illustration, clean rounded silhouette, restrained detailed texture legible when scaled down. Internal form shading only; NO baked ground shadow, no ground patch, pedestal, scenery, grass base, text, UI, grid, watermark or additional unrelated objects. True transparent alpha background, not white/gray/checkerboard. Preserve complete silhouette with transparent margins. Primary request: ONE healthy tropical broadleaf tree with layered rounded green canopy, lighter leaves #83A95A and deep foliage #315C45. A clearly visible warm brown #B77D48 trunk and a modest spread of exposed roots at its base. Canopy broad but not ragged, simple cohesive leaf masses. No fruit, vines, nest, flowers, hanging props, tools, bushes or grass at base. PORTRAIT 2:3 canvas, target 512x768. Tree fills roughly 80% width and 78% height, centered horizontally; root contact point at x50%, y87.5% of full image. Clear empty transparent bottom12.5%. Final game canvas128x192; tree trunk contact must read clearly at small size. Generate only this isolated tree.

### 后续修订记录

[
  {
    "prompt": "Use case: background-extraction. Edit this EXACT supplied tree sprite. KEEP the tree's leaf shapes, branches, trunk, roots, colors, painterly shading, proportions and portrait composition unchanged. REMOVE COMPLETELY the diffuse yellow/green/brown glowing aura and all colored fog outside the actual leaf and wood silhouettes. All empty space right up to the crisp natural silhouette must have fully zero alpha; no halo, no glow, no cast shadow, no ground, no black or white backdrop. Keep foliage and tree trunk solid and opaque, with only a thin antialiased transparent edge. Preserve complete branches and root tips with padding. Output one cleanly cut out tree PNG on a truly transparent background, same portrait2:3 aspect ratio. Do not add text, frame, objects or decorations.",
    "input": "/workspace/scratch/ff11255ce1da/generated_images/exec-acf29f49-35cb-4d89-b32d-90b08a021291.png",
    "output": "/workspace/scratch/ff11255ce1da/generated_images/exec-a4e4d5e7-cbee-4313-9219-427cf5dfd3fa.png",
    "reason": "Request crisp transparent silhouette without external glow."
  }
]

## node_stone

文件：assets/nodes/node_stone.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: single reusable world-resource sprite for the same cute Q-style 2D island game. References: image 1 is art style and camera; image 2 is approved protagonist for painterly softness and outline density, image 3 is approved hut for material shading. Do not reproduce the people, hut or scene. Fixed orthographic top-down oblique view: visible top and front, no vanishing points. Soft light consistently from world upper left. Warm hand-painted game illustration, clean rounded silhouette, restrained detailed texture legible when scaled down. Internal form shading only; NO baked ground shadow, no ground patch, pedestal, scenery, grass base, text, UI, grid, watermark or additional unrelated objects. True transparent alpha background, not white/gray/checkerboard. Preserve complete silhouette with transparent margins. Primary request: ONE low compact pile consisting of four ordinary small gray stones. Rounded varied rocks with a few broad soft facets; warm gray tops and cooler gray sides, no shiny mineral. A hand-gatherable stone resource, not a rock wall. No moss, gems, gold, metallic veins, crystals, pickaxe or other tools. SQUARE canvas target512x512. The pile occupies about65% canvas width and35% canvas height, centered horizontally in LOWER canvas. Lowest stone contact edge centered at x50%, y87.5%; leave empty transparent12.5% below and ample transparent space above. Final game canvas96x96, simple clear rock silhouettes.

## node_fiber

文件：assets/nodes/node_fiber.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: single reusable world-resource sprite for the same cute Q-style 2D island game. References: image 1 is art style and camera; image 2 is approved protagonist for painterly softness and outline density, image 3 is approved hut for material shading. Do not reproduce the people, hut or scene. Fixed orthographic top-down oblique view: visible top and front, no vanishing points. Soft light consistently from world upper left. Warm hand-painted game illustration, clean rounded silhouette, restrained detailed texture legible when scaled down. Internal form shading only; NO baked ground shadow, no ground patch, pedestal, scenery, grass base, text, UI, grid, watermark or additional unrelated objects. True transparent alpha background, not white/gray/checkerboard. Preserve complete silhouette with transparent margins. Primary request: ONE compact clump of soft long narrow tropical grass leaves, collectible raw plant fiber. Light spring green with some straw-green stems, elongated flexible leaf blades with gently rounded tips fanning from one root point, simple recognizable resource silhouette. No berries, flowers, tree branches, dirt, pot, rope or separate scattered stalks. SQUARE canvas target512x512, center x50%, root contact at y87.5%, transparent bottom12.5%. Grass body roughly58%width and65%height, leave good margin; final display96x96. Hard clean cutout alpha beyond the object's real edge: NO aura, glow or diffuse shadow.

## node_berry

文件：assets/nodes/node_berry.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: single reusable world-resource sprite for the same cute Q-style 2D island game. References: image 1 is art style and camera; image 2 is approved protagonist for painterly softness and outline density, image 3 is approved hut for material shading. Do not reproduce the people, hut or scene. Fixed orthographic top-down oblique view: visible top and front, no vanishing points. Soft light consistently from world upper left. Warm hand-painted game illustration, clean rounded silhouette, restrained detailed texture legible when scaled down. Internal form shading only; NO baked ground shadow, no ground patch, pedestal, scenery, grass base, text, UI, grid, watermark or additional unrelated objects. True transparent alpha background, not white/gray/checkerboard. Preserve complete silhouette with transparent margins. Primary request: ONE low round tropical berry shrub, soft full masses of broad rounded green leaves with clearly readable small clusters of ripe bright red round berries nestled among leaves. Lower rounded silhouette distinct from tall narrow fiber grass. No basket, flowerpot, ground mound, fruit fallen outside bush, flowers, fence or props. SQUARE target512x512, centeredx50%, root bottom contact aty87.5%, body approximately68%width and50%height with transparent bottom12.5%. Display96x96, berries must remain readable. Clean precise alpha silhouette: no glow, halo, dark fog or drop shadow.

## node_coconut

文件：assets/nodes/node_coconut.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Asset type: single reusable world-resource sprite for the same cute Q-style 2D island game. References: image 1 is art style and camera; image 2 is approved protagonist for painterly softness and outline density, image 3 is approved hut for material shading. Do not reproduce the people, hut or scene. Fixed orthographic top-down oblique view: visible top and front, no vanishing points. Soft light consistently from world upper left. Warm hand-painted game illustration, clean rounded silhouette, restrained detailed texture legible when scaled down. Internal form shading only; NO baked ground shadow, no ground patch, pedestal, scenery, grass base, text, UI, grid, watermark or additional unrelated objects. True transparent alpha background, not white/gray/checkerboard. Preserve complete silhouette with transparent margins. Primary request: TWO small WHOLE ripe brown coconuts close together as one tiny collectible ground-resource cluster. Fibrous warm-brown shell with restrained strokes, one coconut clearly showing three little dark dimples. Entire uncut closed coconuts, no white coconut flesh, drinking straw, bottle, palm, leaves, basket, dirt or sand patch. SQUARE target512x512. This is a deliberately SMALL sprite surrounded by LOTS OF empty transparency: cluster only42%canvas width and26%canvas height; centerx50%, lowest coconut edgeaty87.5%. Final canvas96x96, visible coconut size much smaller than hero. Clean alpha cutout, no groundshadow, no glowing halo.

## building_campfire

文件：assets/buildings/building_campfire.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Create ONE transparent game sprite: a simple UNLIT campfire base for a cute hand-painted 2D island survival game. Reference image1 only defines warmwood painterly style, image2 only overallvisualstyle and elevated orthographicgamecamera. A low circular ring of7–9 chunky smooth ordinary graystones, containing3–4 short warmbrown dry wood logs crossed neatly. See top of oval ring and fronts of stones. Logs not burnt. Absolutely NO fire, flame, smoke, glow, embers, charcoal, sparks, red/orange lighting, pot, tripod, food, people or grass. NO ground/soil disk beneath; gaps between rocks and logs reveal genuine transparent alpha. No groundcastshadow. Soft upperleftlighting, clean rounded silhouettes, small-scale readability, restrained subtle internalpainttexture matching hut. Square canvas with entire wide low object occupying central75%width and lower-middleheight, foremoststones bottoms near87.5%height, groundpivotx50%; ample clearpadding, nothingcropped. No text/numbers/UI/watermark/checkerboardpattern.

## building_hut

文件：assets/buildings/building_hut.png

实际尺寸：1254 × 1254。

Use case: stylized-concept. Production asset for a cute hand-painted 2D tropical island survival game. Use the provided concept image ONLY for style, colors, soft painted rendering, and orthographic oblique top-down camera (can see top and front). Do not reproduce its scene or UI. Clean rounded silhouette, restrained detail readable when small, subtle warm outlines not thick black outlines, soft upper-left illumination. No photorealism, no plastic 3D, no pixel art. Render only the specified isolated subject with TRUE transparent alpha background; no ground, no base/platform, no cast ground shadow, no checkerboard painted in image, no label, lettering, logo, watermark, frame or additional objects. Full silhouette and ample clear margin.
Subject: ONE modest cute primitive wooden island hut, complete and freestanding, warmly colored #B77D48 wood posts and simple board walls, simple golden straw/thatch gable roof. Doorway directly faces the BOTTOM of screen, front facade symmetrical, roof top visible from fixed elevated orthographic game camera. Primitive handmade but neat, solid readable shape; no interior cutaway or furniture visible. No steps projecting beyond walls, no porch, ground slab, fenced yard, plant pots, hanging tools, people, decorations or lights. Match the reference's wooden material and painterly softness, not its green hologram. Square 1024x1024 canvas target; structure fits within central 80% of width, roof top at approx10%, front foundation contact baseline at87.5% height, bottom center pivot x50%. True transparency all around and below. This has a3x3 tile logical footprint but do NOT draw tiles/grid. One orientation and one building only.

## icon_axe

文件：assets/icons/icon_axe.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: exactly ONE primitive stone axe. A short warm brown wooden handle runs diagonally from lower-left to upper-right. At its upper-right end, a broad ordinary gray STONE blade is lashed securely with a few pale plant-fiber straps. Stone blade shape is asymmetrical and visibly sharpened on one side, simple facets, not metal. Keep the whole handle and blade inside the padding. No hand, no pickaxe, no hammer, no extra stone or equipment. The silhouette must immediately read as a stone axe at small size.

## icon_wood

文件：assets/icons/icon_wood.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: exactly TWO short warm-brown timber logs, stacked closely as one compact icon. Simple bark and rounded ends, with clear pale honey-colored cut endgrain and only a few growth rings. Match the brown wood material of the hut reference. Logs overlap enough to read as a small inventory bundle, but are NOT tied. No rope, no leaves, no axe, no tree, no grass or base.

## icon_stone

文件：assets/icons/icon_stone.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: exactly TWO ordinary gray stones nestled together as one compact inventory icon, a larger stone behind-left and a smaller one front-right. Rounded sturdy silhouettes with a few gentle broad facets, light warm gray illuminated surfaces, darker gray sides. Simple hand-gathered rocks. No crystals, ore, gold veins, metallic shine, moss, grass, ground or tools.

## icon_fiber

文件：assets/icons/icon_fiber.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: ONE small loose bundle of RAW unprocessed plant fiber strands. Pale sage green and straw-yellow long thin flexible blades/fibers aligned together diagonally, loosely gathered and gently fanned at the ends. Several broad simple visible strands so the material stays legible at 40 pixels. It is harvested plant material, NOT a rope or fabric. No braiding, no coiling, no rope tie, no knot, no band, no paper label, no tool, no roots, no flower or berries. Fresh green and creamy straw tones must distinguish it from the tan finished rope icon.

## icon_rope

文件：assets/icons/icon_rope.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: ONE compact coil of hand-made tan plant rope, a continuous moderately thick rope wound into two or three clear round loops with one short free tail. Simple lightly suggested twisted fiber texture, warm honey-beige color matching the hut's lashings, soft upper-left highlights. The large shape is a tidy rope coil with a visible central opening; it should remain obvious at 40 pixels. No raw loose grass, no giant knot, no metal hook, no canvas, no hand, no tool or extra props.

## icon_berry

文件：assets/icons/icon_berry.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: exactly THREE plump round RED berries clustered together with exactly ONE small simple green leaf attached at the top. Friendly chunky shapes, restrained painterly red shading with broad upper-left highlights, saturated warm red rather than pink or orange. No faces or seeds; no blackberries/grapes/strawberry shape. Keep each of the three fruits distinctly countable in the silhouette. One small leaf only, no additional fruit, no shrub, no stem branches, no basket, no bowl, no bottle or ground.

## icon_coconut

文件：assets/icons/icon_coconut.png

实际尺寸：1254 × 1254。

Use case: stylized-concept.
Asset type: one independent inventory PNG icon for a cute hand-painted tropical island survival game.
The two input images are STYLE references only. Match their warm watercolor-gouache brushwork, clean softly defined silhouette, restrained surface texture and warm friendly colors. Do not draw their character or hut.
Transparent scene: genuinely transparent alpha background. No background, no floor, no contact or cast shadow, no badge, no frame, no text, no numbers, no watermark.
Square canvas target 256x256. One compact centered item composition with about 14% clear padding on all sides. The final in-game display is 40x40, so use bold simple readable forms, sparse detail, gentle dimensional shading from the upper-left, no hard black outline, no photorealism or glossy plastic 3D.

Subject: exactly ONE whole mature brown coconut, softly oval round sturdy silhouette, subtle short fibrous shell brushmarks, three small dark recessed dimples clustered on the upper-facing end. View from a gentle top-down oblique angle so those three dimples are visible. Warm earthy brown with gentle honey-brown light from upper-left, simple large readable form. The coconut is completely closed and intact, with no white cut flesh, no split halves, no straw, no flower, no drink, no palm leaves, no face or eyes, no bowl or ground.
