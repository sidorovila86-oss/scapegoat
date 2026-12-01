# Обложка Scapegoat

## Готово

Обложка собрана из картинки автора (ярко-жёлтый козёл отпущения, на него указывают руки).

- **`build/scapegoat_cover_630x500.png`** — то, что загружается на itch (630×500, формат обложки проекта).
- **`build/scapegoat_cover_big.png`** — та же обложка крупно (1495×1187), для правок и для страницы джема.

## Что было с исходником

Исходник 1495×1052 (3:2). Руки по краям **обрезаны самим кадром**: если резать бока под
формат 5:4, часть рук уйдёт. Но фон — ровный чёрный, поэтому сделано иначе:
сверху и снизу срезано пустое чёрное поле, а холст добит чёрным до 5:4 (62% добавки — сверху,
чтобы осталось место под название). Шва не видно, руки целы, козёл по центру.
После уменьшения чуть поднял контраст и насыщенность (×1.18 и ×1.12): гравюра после
ресайза чуть серела.

## Что осталось сделать

1. **Нанести название.** Свободное чёрное поле сверху — под «SCAPEGOAT».
   Делать в Pixelorama, шрифт — готический пиксельный, как в игре.
   Ставить в верхней трети, над рогами, не закрывая голову козла.
2. Загрузить на itch в поле **Cover image** (630×500).

## Если понадобится другой вариант

Стиль этой картинки: **двухцветная гравюра** — чёрный фон и один насыщенный жёлтый
`#e0c000`, грубые штрихи, ни градиентов, ни полутонов. Промпт под этот стиль:

```
Two-colour linocut poster, only black and saturated yellow ink (#e0c000) on a flat black
background, no gradients, no greys. A goat's head centred in the frame, empty black eyes,
a faint smile, long horns and hanging ears, a shaggy mane falling into a flat base.
Around it, disembodied hands in medieval sleeves and lace cuffs enter from every edge,
all index fingers pointing at the goat. Woodcut texture, rough gouged strokes, high
contrast, screenprint feel, 5:4 aspect ratio.
No text, no letters, no watermark.
Negative: photorealism, 3D, colour gradients, soft shading, multiple colours, blue glow.
```
