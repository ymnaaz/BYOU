-- ============================================================================
-- BYOU Supabase Migration 007: Fix 16 JANGGAL Products, Shades, Images & Links
-- Scope: ONLY the 16 JANGGAL products (legacy_id: 103, 106, 110, 115, 120,
--        121, 122, 123, 124, 126, 127, 128, 129, 130, 131, 132).
-- Guard: ZERO changes to the 12 ACC products or any other untouched product.
-- Safety: Non-destructive, idempotent (ON CONFLICT DO UPDATE), wrapped in
--         BEGIN...COMMIT. Review before executing in Supabase SQL Editor.
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- A1. [106] Wardah Lightening Fresh BB Tint
-- Source: Guardian Indonesia Official Store (media_gallery[2] shade-specific)
-- Note: 02 Light Ivory (22N) not available on Guardian; kept NULL (fallback).
-- ----------------------------------------------------------------------------
UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/52/3125729~2_20260702152259_4735.png?format=jpeg'
WHERE product_id = '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7' AND name = '01 Neutral Fair';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/7/3125791~2_20260702152310_9904.png?format=jpeg'
WHERE product_id = '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7' AND name = '03 Warm Ivory';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/89/3125792~2_20260702152322_6539.png?format=jpeg'
WHERE product_id = '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7' AND name = '04 Natural Beige';

-- ----------------------------------------------------------------------------
-- A2. [115] Studio Tropik DreamSetter Airbrush Cover Cushion
-- Source: Official Website (studiotropik.com/products.json) — 12 official shades
-- ----------------------------------------------------------------------------
UPDATE public.products
SET image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION-01.jpg?v=1781100128'
WHERE id = '7970ed36-28c1-42b0-8625-2959d63b4e1b';

INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'NC01', '#F4DFCF', 'Light', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_NC01_d9b6b8ca-4303-42e6-b1bd-aca7992be358.jpg?v=1753891326', 1),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'N01',  '#F2D9C4', 'Light', 'Neutral', 'Warm Spring, Cool Summer', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_N01_4587bc37-9d22-4465-9e5e-073f7fdf7cdf.jpg?v=1753891373', 2),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'N02',  '#ECCFB5', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_N02_785d3825-de6e-4a0f-9387-7fa7439e87a0.jpg?v=1753891398', 3),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'W02',  '#E9C7A3', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_W02_ed23b2d7-7a43-4aa3-9b7b-86764acc9a65.jpg?v=1753891428', 4),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'N03',  '#E0BE9F', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_N03_0c0fe7c2-39ae-4b16-b419-6812566434a3.jpg?v=1753891461', 5),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'W03',  '#DDB892', 'Medium', 'Warm', 'Warm Autumn, Warm Spring', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_W03_f5a68ad6-940a-44d3-b58e-97f8ba88e894.jpg?v=1753891489', 6),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'NC04', '#D7B298', 'Medium', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_NC04_477bfc20-0de0-4505-a7fd-50679b185581.jpg?v=1753891517', 7),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'N04',  '#CFA787', 'Medium', 'Neutral', 'Warm Autumn, Cool Winter', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_N04_58588a55-31db-4aaf-af64-d9fd41accd26.jpg?v=1753891543', 8),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'W04',  '#CCA17C', 'Medium', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_W04_28d66c37-86c4-4189-bcee-f4c66788d55d.jpg?v=1753891570', 9),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'W4.5', '#C29570', 'Medium, Deep', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_W4_5_e288d67b-2ce2-46f4-951f-adc70d48acda.jpg?v=1753891603', 10),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'N05',  '#B78B68', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_N05_2c0389f0-9920-417b-9d8c-9a074c231674.jpg?v=1753891638', 11),
  ('7970ed36-28c1-42b0-8625-2959d63b4e1b', 'W08',  '#9A6B49', 'Deep', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CUSHION_KATALOG_W08_980a0fb7-1d06-42b7-a0b8-a34290ee73ff.jpg?v=1753891672', 12)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = EXCLUDED.shade_image_url,
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- A3. [122] ESQA Minimalist Blurring Serum Skin Tint SPF 35 PA++
-- Source: Official Website (esqacosmetics.com/products.json) — 10 official shades
-- ----------------------------------------------------------------------------
INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Milkshake', '#F2ECDE', 'Light', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-01.jpg?v=1729072868', 1),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Vanilla',   '#F4E6D0', 'Light', 'Neutral', 'Warm Spring, Cool Summer', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-02.jpg?v=1729072868', 2),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Custard',   '#F3D19B', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-03.jpg?v=1729072868', 3),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Granola',   '#E0B997', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-04.jpg?v=1729072868', 4),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Caramel',   '#E9BD7A', 'Medium', 'Warm', 'Warm Autumn, Warm Spring', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-05.jpg?v=1729072868', 5),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Biscuit',   '#D6AD91', 'Medium', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-06.jpg?v=1729072869', 6),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Pancake',   '#EBBE88', 'Medium', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-07.jpg?v=1729072868', 7),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Truffle',   '#C79165', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-08.jpg?v=1729072868', 8),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Toffee',    '#E1AB6B', 'Medium, Deep', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-09.jpg?v=1729072868', 9),
  ('8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af', 'Latte',     '#A05937', 'Deep', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_IMAGE_VARIANT-10.jpg?v=1729072869', 10)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = EXCLUDED.shade_image_url,
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- A4a. [123] ESQA Flawless Liquid Concealer
-- Source: Official Website (esqacosmetics.com/products.json) — 10 official shades
-- Note: Official catalog provides 2 distinct product shots (Vanilla & Custard);
--       other 8 shades kept NULL (clean fallback to parent image, never mixed).
-- ----------------------------------------------------------------------------
INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Milkshake', '#F2ECDE', 'Light', 'Cool', 'Cool Summer, Cool Winter', NULL, 1),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Vanilla',   '#F4E6D0', 'Light', 'Neutral', 'Warm Spring, Cool Summer', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/vanilla_1e74869e-8c66-4873-80cc-7a8b9bf9fffe.jpg?v=1636354070', 2),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Custard',   '#F3D19B', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/custard_3eda7abe-a648-459e-a1e4-1aac5c3dfe1b.jpg?v=1636354046', 3),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Granola',   '#E0B997', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', NULL, 4),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Caramel',   '#E9BD7A', 'Medium', 'Warm', 'Warm Autumn, Warm Spring', NULL, 5),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Biscuit',   '#D6AD91', 'Medium', 'Cool', 'Cool Summer, Cool Winter', NULL, 6),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Truffle',   '#C79165', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter', NULL, 7),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Pancake',   '#EBBE88', 'Medium', 'Warm', 'Warm Autumn', NULL, 8),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Toffee',    '#E1AB6B', 'Medium, Deep', 'Warm', 'Warm Autumn', NULL, 9),
  ('71808004-a9b7-4ea4-aaf9-418b03436c19', 'Latte',     '#A05937', 'Deep', 'Warm', 'Warm Autumn', NULL, 10)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = COALESCE(EXCLUDED.shade_image_url, public.shades.shade_image_url),
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- A4b. [124] ESQA Flawless Cushion Serum SPF 50+ PA+++
-- Source: Official Website (esqacosmetics.com/products.json) — 8 official shades
-- ----------------------------------------------------------------------------
INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Milkshake', '#F2ECDE', 'Light', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/MILKSHAKE_bbaadfb5-c9b4-4f80-9ac6-a5edfa898b20.jpg?v=1729063166', 1),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Vanilla',   '#F4E6D0', 'Light', 'Neutral', 'Warm Spring, Cool Summer', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/VANILLA_ee21f59e-3a11-4d40-a15c-801662f39ccc.jpg?v=1729063182', 2),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Custard',   '#F3D19B', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/CUSTARD_70d145f5-761e-4746-b2aa-8436f09acefe.jpg?v=1729063325', 3),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Granola',   '#E0B997', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/GRANOLA_9ee1a33d-0744-4088-8bd6-caa671ea64c4.jpg?v=1729063341', 4),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Caramel',   '#E9BD7A', 'Medium', 'Warm', 'Warm Autumn, Warm Spring', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/CARAMEL_be63a661-6c81-4834-abc5-b33519d2da72.jpg?v=1729063361', 5),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Biscuit',   '#D6AD91', 'Medium', 'Cool', 'Cool Summer, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/BISCUIT_9818a950-23ac-4d47-8e0b-8adc6eba1dfb.jpg?v=1729063379', 6),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Pancake',   '#EBBE88', 'Medium', 'Warm', 'Warm Autumn', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/PANCAKE_fe7de4db-1a2e-40b0-bbe8-f0f6d9bfc735.jpg?v=1729063440', 7),
  ('948510e7-db10-4d9e-9fbd-85cc870ae065', 'Truffle',   '#C79165', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter', 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/TRUFFLE_aced9979-68a5-4e8e-baec-3a5ecfbba457.jpg?v=1729063420', 8)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = EXCLUDED.shade_image_url,
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- A4c. [127] Rose All Day The Realest Lightweight Skin Tint
-- Fix brand/name mojibake + insert 10 official shades + 3 verified Guardian gal[2] photos
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand = 'Rose All Day',
    name  = 'Rose All Day The Realest Lightweight Skin Tint'
WHERE id = '1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5';

INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Fair',           '#F4DFD0', 'Light', 'Cool', 'Cool Summer, Cool Winter', NULL, 1),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Light',          '#EED3BD', 'Light', 'Neutral', 'Warm Spring, Cool Summer', 'https://guardianindonesia.co.id/media/catalog/product/37/3125191~2_20250926150151_6199.png?format=jpeg', 2),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Beige',          '#E5C2A1', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn', 'https://guardianindonesia.co.id/media/catalog/product/16/3125170~2_20250926150210_9751.png?format=jpeg', 3),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Warm Beige',     '#DCBA96', 'Light, Medium', 'Warm', 'Warm Autumn, Warm Spring', 'https://guardianindonesia.co.id/media/catalog/product/27/3125192~2_20250926150229_7953.png?format=jpeg', 4),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Medium Neutral', '#D4AE8D', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', NULL, 5),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Sand',           '#CCA27D', 'Medium', 'Warm', 'Warm Autumn', NULL, 6),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Honey',          '#C59A74', 'Medium', 'Neutral', 'Warm Autumn, Cool Winter', NULL, 7),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Warm Honey',     '#BA8C65', 'Medium, Deep', 'Warm', 'Warm Autumn', NULL, 8),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Caramel',        '#AA7B56', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter', NULL, 9),
  ('1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5', 'Toffee',         '#946542', 'Deep', 'Warm', 'Warm Autumn', NULL, 10)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = COALESCE(EXCLUDED.shade_image_url, public.shades.shade_image_url),
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- A4d. [128] Rose All Day The Realest Airyfit Glow Cushion
-- Fix brand/name mojibake + insert 10 official shades
-- Note: Per-shade Glow Cushion photos not available on Guardian (only Matte
--       Cushion listed; strictly not mixed). Kept NULL (fallback to parent).
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand = 'Rose All Day',
    name  = 'Rose All Day The Realest Airyfit Glow Cushion'
WHERE id = '7767af43-605d-4573-b71d-a0d696c0bb82';

INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Fair',           '#F4DFD0', 'Light', 'Cool', 'Cool Summer, Cool Winter', NULL, 1),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Light',          '#EED3BD', 'Light', 'Neutral', 'Warm Spring, Cool Summer', NULL, 2),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Beige',          '#E5C2A1', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer', NULL, 3),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Warm Beige',     '#DCBA96', 'Light, Medium', 'Warm', 'Warm Autumn, Warm Spring', NULL, 4),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Sage',           '#D8BA97', 'Light, Medium', 'Neutral', 'Warm Autumn', NULL, 5),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Medium Neutral', '#D4AE8D', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer', NULL, 6),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Sand',           '#CCA27D', 'Medium', 'Warm', 'Warm Autumn', NULL, 7),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Honey',          '#C59A74', 'Medium', 'Neutral', 'Warm Autumn, Cool Winter', NULL, 8),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Warm Honey',     '#BA8C65', 'Medium, Deep', 'Warm', 'Warm Autumn', NULL, 9),
  ('7767af43-605d-4573-b71d-a0d696c0bb82', 'Caramel',        '#AA7B56', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter', NULL, 10)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- B1. [126] ESQA Goddess Eyeshadow Palette
-- Source: Official Website (esqacosmetics.com/products.json) — visually verified
--         open-palette photos for Bronze, Pink, and Peach Goddess.
-- ----------------------------------------------------------------------------
UPDATE public.shades
SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/bronze_swatch.jpg?v=1682583453'
WHERE product_id = 'fe606df6-d86b-422d-89ff-c1b1321876af' AND name = 'Bronze Goddess';

UPDATE public.shades
SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/pink_swatch.jpg?v=1682583453'
WHERE product_id = 'fe606df6-d86b-422d-89ff-c1b1321876af' AND name = 'Pink Goddess';

UPDATE public.shades
SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/peach_swatch.jpg?v=1682583453'
WHERE product_id = 'fe606df6-d86b-422d-89ff-c1b1321876af' AND name = 'Peach Goddess';

-- ----------------------------------------------------------------------------
-- B2. [121] SOMETHINC THE NOBLES Eyeshadow Palette
-- Fix Vol. 2 shade photo (visually verified official Vol. 2 purple palette)
-- and update Shopee link to active listing carrying Vol. 1 & Vol. 2.
-- ----------------------------------------------------------------------------
UPDATE public.products
SET shopee_url = 'https://shopee.co.id/SOMETHINC-The-Nobles-Pro-Pocket-Eyeshadow-Palette-SisterBeauty-Somethinc-The-Nobles-Eyeshadow-Palette-Volume-1-Eyeshadow-Daily-Look-Volume-2-Eyeshadow-Glam-Look-i.851665924.23981106473'
WHERE id = 'c12f43a9-073f-4601-8081-f7a72a5f180a';

UPDATE public.shades
SET shade_image_url = 'https://img.lazcdn.com/g/p/ad0410462c47cd861febc6c4da6b2af0.jpg_720x720q80.jpg'
WHERE product_id = 'c12f43a9-073f-4601-8081-f7a72a5f180a' AND name = 'Vol. 2 Cool Mauve & Berry';

-- ----------------------------------------------------------------------------
-- B3. [110] Wardah Exclusive Eyeshadow Palette
-- Source: Sociolla (01 Sunset Brown) & Watsons Official Store on Lazada (02 Rose Glow)
-- ----------------------------------------------------------------------------
UPDATE public.shades
SET shade_image_url = 'https://s3-ap-southeast-1.amazonaws.com/img-sociolla/img/p/3/0/0/2/9/30029-large_default.jpg'
WHERE product_id = '88abfb07-bab8-4b75-8922-d807d1ed57c1' AND name = '01 Sunset Brown';

UPDATE public.shades
SET shade_image_url = 'https://img.lazcdn.com/g/p/60f0fdb937ed756297f3026f88a2b33a.jpg_720x720q80.jpg'
WHERE product_id = '88abfb07-bab8-4b75-8922-d807d1ed57c1' AND name = '02 Rose Glow';

-- ----------------------------------------------------------------------------
-- B4. [120] SECONDATE Saturn Return Eyeshadow Palette X SARA ROBERT
-- Source: Sociolla / SOCO (visually verified official SECONDATE x SARA ROBERT)
-- Replaces wrong Somethinc The Nobles photo.
-- ----------------------------------------------------------------------------
UPDATE public.products
SET image_url = 'https://images.soco.id/3d28898d-eb53-45ec-838f-b81f65214bab-image-0-1749541718046'
WHERE id = '6227cd09-0046-42f4-9b20-9cb4b3ea696e';

UPDATE public.shades
SET shade_image_url = 'https://images.soco.id/3d28898d-eb53-45ec-838f-b81f65214bab-image-0-1749541718046'
WHERE product_id = '6227cd09-0046-42f4-9b20-9cb4b3ea696e' AND name = 'Cosmic Palette';

-- ----------------------------------------------------------------------------
-- C1. [129] Rose All Day Cheeky Flush Liquid Blush
-- Fix brand/name mojibake + Ma Cherie mojibake + ALL 7 distinct shade photos
-- Source: Guardian Indonesia Official Store (media_gallery[3] / media_gallery[2])
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand = 'Rose All Day',
    name  = 'Rose All Day Cheeky Flush Liquid Blush'
WHERE id = '9fece590-76fd-4157-beb7-5ac8cc26b89b';

UPDATE public.shades
SET name = 'Ma Cherie',
    shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/16/3125148~3_20250717144259_7125.png?format=jpeg'
WHERE id = '105fe576-f008-408c-8a71-1eb49b4747f6';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/24/3125206~3_20250717143125_7896.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Summer Crush';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/76/3125205~3_20250717143107_9045.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Dear Diary';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/37/3125147~3_20250717144406_9655.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Autumn Breeze';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/50/3125149~3_20250717144319_8156.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Pink Serenade';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/25/3128957~2_20260618144702_4703.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Love Letter';

UPDATE public.shades
SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/39/3128958~2_20260618144815_4226.png?format=jpeg'
WHERE product_id = '9fece590-76fd-4157-beb7-5ac8cc26b89b' AND name = 'Picture Perfect';

-- ----------------------------------------------------------------------------
-- C2. [130] Rose All Day Cheeky Veil Powder Blush
-- Fix brand/name mojibake + insert 6 official shades + 3 verified Guardian gal[3]
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand = 'Rose All Day',
    name  = 'Rose All Day Cheeky Veil Powder Blush'
WHERE id = '52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169';

INSERT INTO public.shades (product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order)
VALUES
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Cheek You Later',      '#B8747E', 'Light, Medium, Deep', 'Cool', 'Cool Summer, Cool Winter', NULL, 1),
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Too Cheek To Be True', '#F28BB2', 'Light, Medium', 'Cool', 'Cool Summer', NULL, 2),
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Cheek-A-Boo',          '#E67A62', 'Light, Medium, Deep', 'Warm', 'Warm Spring, Warm Autumn', 'https://guardianindonesia.co.id/media/catalog/product/42/3125203~3_20250717143646_4615.png?format=jpeg', 3),
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Cheek It Out',         '#DC6E7D', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer', NULL, 4),
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Nice To Cheek You',    '#E47D82', 'Light, Medium, Deep', 'Warm', 'Warm Spring, Warm Autumn', 'https://guardianindonesia.co.id/media/catalog/product/59/3125202~3_20250717143818_1177.png?format=jpeg', 5),
  ('52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169', 'Who''s That Cheek?',   '#EE8278', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer', 'https://guardianindonesia.co.id/media/catalog/product/8/3125204~3_20250717143705_6238.png?format=jpeg', 6)
ON CONFLICT (product_id, name) DO UPDATE
SET color_hex = EXCLUDED.color_hex,
    skin_tone = EXCLUDED.skin_tone,
    undertone = EXCLUDED.undertone,
    personal_color = EXCLUDED.personal_color,
    shade_image_url = COALESCE(EXCLUDED.shade_image_url, public.shades.shade_image_url),
    sort_order = EXCLUDED.sort_order;

-- ----------------------------------------------------------------------------
-- D1. [103] Emina Glosszilla Lightweight Lip Jelly Vinyl
-- Fix wrong Shopee link (old link redirected to unrelated Emina item) +
-- update 8 core shades with visually verified Guardian media_gallery[2] photos.
-- ----------------------------------------------------------------------------
UPDATE public.products
SET shopee_url = 'https://shopee.co.id/Emina-Glosszilla-Lightweight-Lip-Jelly-Vinyl-3gr-Transferproof-Gloss-Longlasting-Stain-Intense-Color-Plumpy-Transferproof-Tahan-Lama-Cocok-untuk-Bibir-Sensitif-Ringan-Tidak-Lengket-Mengandung-Vit-E-Oil-Complex-dan-Hyaluronic-Acid-i.186214521.45803296231'
WHERE id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9';

UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/25/3127606~2_20251224120328_5549.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '01 Redwood';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/98/3127607~2_20251224120347_1877.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '02 Tangerine';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/17/3127608~2_20251224120337_1772.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '03 Peach Chill';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3127609~2_20251224120317_7220.png?format=jpeg'  WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '04 Giving Mocca';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/96/3127610~2_20251224115647_8016.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '05 Demure Petal';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/97/3127631~2_20251224120146_9830.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '06 Rosy Era';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3127632~2_20251224120219_9510.png?format=jpeg'  WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '07 Pink Aesthetic';
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/45/3127633~2_20251224120202_9742.png?format=jpeg' WHERE product_id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9' AND name = '08 Mauve Math';

-- ----------------------------------------------------------------------------
-- D2. [131] Rose All Day Lip Gloss Pill
-- Fix brand/name mojibake + replace wrong generic product image with verified
-- official Rose All Day Lip Gloss Pill photo (Sociolla). Shopee link KEPT!
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand     = 'Rose All Day',
    name      = 'Rose All Day Lip Gloss Pill',
    image_url = 'https://s3-ap-southeast-1.amazonaws.com/img-sociolla/img/p/3/6/6/4/5/36645-large_default.jpg'
WHERE id = 'd1d3349a-dbf0-4c8c-ba24-c3e0a54b851c';

-- ----------------------------------------------------------------------------
-- D3. [132] Rose All Day Frosty Coat Lip Oil
-- Fix brand/name mojibake. Shopee link KEPT!
-- Reset visually-identical Guardian gal[1] shade URLs to NULL so shades fall
-- back cleanly to verified official packshot products.image_url without
-- displaying misleading duplicate 5-swatch pink packshot for other shades.
-- ----------------------------------------------------------------------------
UPDATE public.products
SET brand = 'Rose All Day',
    name  = 'Rose All Day Frosty Coat Lip Oil'
WHERE id = '24b11994-ea56-4365-b60e-6f8922880c36';

UPDATE public.shades
SET shade_image_url = NULL
WHERE product_id = '24b11994-ea56-4365-b60e-6f8922880c36'
  AND name IN ('Strawberry Glaze', 'Watermelon Glaze', 'Cherry Glaze');

COMMIT;
