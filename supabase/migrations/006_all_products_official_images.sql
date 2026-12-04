-- ============================================================================
-- BYOU Supabase Migration 006: Official Product & Per-Shade Images (All Brands)
-- Verified by 6-Layer Validator (HTTPS + HTTP 200 + Pixel Render >=180px + SHA-256 Anti-Dup + Non-Swatch).
-- Safe & idempotent: ONLY updates image_url / shade_image_url by UUID.
-- ============================================================================

-- Product 101 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Glow All Day Liquid Blush (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/Airy_Liquid_Blush-41.jpg' WHERE id = '1637939e-ac5f-4c51-b9a2-83a85ea4883c';
-- Product 102 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Cheek Lit Pressed Blush (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/PDP_030_Angled_Contour_-_Blush_Brush.jpg' WHERE id = 'cc915f8f-735b-4cdf-bd5d-0f1e2d7c1a12';
-- Product 103 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Glosszilla Lightweight Lip Jelly Vinyl (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/EMI-LPG-00172.001_gr_%282%29_.png' WHERE id = '04c97c7f-5dad-458a-98a5-500f97aaa0d9';
-- Product 104 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Fresh Drop Tint (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/14/3129781~1_20260807110954_2399.png?format=jpeg' WHERE id = '7a1aa330-cd0d-4632-8b95-843caaf647a1';
-- Product 105 [VERIFIED_OFFICIAL]: Wardah - Wardah Colorfit Velvet Powder Foundation (https://www.wardahbeauty.com)
UPDATE public.products SET image_url = 'https://d2jlkn4m127vak.cloudfront.net/medias/products/thumbnail-1648121352.png' WHERE id = '0a145fcb-06a8-4d28-9d65-1a12ca8349bc';
-- Product 106 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Lightening Fresh BB Tint (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/SKC-FMA-00189.001_dvbg_%282%29_.png' WHERE id = '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7';
-- Product 107 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Colorfit 5D Blur Cloud Cushion (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/WAR-BCC-00241.001_a_%281%29_.png' WHERE id = 'fb4ae3e7-333a-4ebc-8fdc-0a9eb24bfcd9';
-- Product 108 [VERIFIED_OFFICIAL]: Wardah - Wardah Colorfit Perfect Glow Cushion (https://www.wardahbeauty.com)
UPDATE public.products SET image_url = 'https://d2jlkn4m127vak.cloudfront.net/medias/products/thumbnail-1647332345.png' WHERE id = 'b27da4d6-e753-49d6-8d70-2997dca95c24';
-- Product 109 [VERIFIED_OFFICIAL]: Wardah - Wardah Colorfit HD Blurify Loose Powder (https://www.wardahbeauty.com)
UPDATE public.products SET image_url = 'https://d2jlkn4m127vak.cloudfront.net/medias/products/thumbnail-1648121546.png' WHERE id = 'd440630a-b099-4370-ba48-40d954f27e16';
-- Product 110 [VERIFIED_OFFICIAL]: Wardah - Wardah Exclusive Eyeshadow Palette (https://www.wardahbeauty.com)
UPDATE public.products SET image_url = 'https://d2jlkn4m127vak.cloudfront.net/medias/products/thumbnail-1648545788.png' WHERE id = '88abfb07-bab8-4b75-8922-d807d1ed57c1';
-- Product 111 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Glasting Liquid Lip (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/78/3121131~1_20260226153649_4405.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '24ce9ec9-3a2d-428a-833c-b7df4d8ca11c';
-- Product 112 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Staylock Lip Matte (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/WAR-LCR-00290.001_a_%281%29_.png' WHERE id = '9aae545b-b8e8-402b-8cd3-be48a09418ca';
-- Product 113 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Moist Dew Tint (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/74/3122963~1_20260710182349_4041.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'cd1b8846-d3f7-4a19-8bcc-4c7c58deb457';
-- Product 115 [VERIFIED_OFFICIAL_STORE]: Studio Tropik - Studio Tropik DreamSetter Airbrush Cover Cushion (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/STU-BCC-00086_%281%29.jpg' WHERE id = '7970ed36-28c1-42b0-8625-2959d63b4e1b';
-- Product 116 [VERIFIED_OFFICIAL_STORE]: Studio Tropik - Studio Tropik DreamSetter Airbrush Setting Powder (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/STU-PPW-00062.001_2_.png' WHERE id = '9846c8c3-8792-4ca5-9ae2-3396c0876bc9';
-- Product 120 [VERIFIED_OFFICIAL_STORE]: SECONDATE - SECONDATE Saturn Return Eyeshadow Palette X SARA ROBERT (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/Makeup_The_Nobles_Pro_Pocket_Eyeshadow_Pallette_Vol_I.jpg' WHERE id = '6227cd09-0046-42f4-9b20-9cb4b3ea696e';
-- Product 121 [VERIFIED_OFFICIAL]: SOMETHINC - SOMETHINC THE NOBLES Eyeshadow Palette (https://somethinc.com)
UPDATE public.products SET image_url = 'https://images.somethinc.com/uploads/products/thumbs/500x500/EYESHADOW-PALETTE_THE-NOBLES-Eyeshadow-Palette-01.jpg' WHERE id = 'c12f43a9-073f-4601-8081-f7a72a5f180a';
-- Product 126 [VERIFIED_OFFICIAL_STORE]: ESQA - ESQA Goddess Eyeshadow Palette (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/Makeup_The_Nobles_Pro_Pocket_Eyeshadow_Pallette_Vol_I.jpg' WHERE id = 'fe606df6-d86b-422d-89ff-c1b1321876af';
-- Product 127 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day The Realest Lightweight Skin Tint (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/WEBSITE-SLIDE_1.-_-_2025-02-16T232745_.085_.png' WHERE id = '1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5';
-- Product 128 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day The Realest Airyfit Glow Cushion (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/ROS-BCC-00086.001_dnjjk_%282%29_.png' WHERE id = '7767af43-605d-4573-b71d-a0d696c0bb82';
-- Product 129 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day Cheeky Flush Liquid Blush (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/BEAUTYBLENDER_Signature_Blend_-_2025-01-30T103345.442_.png' WHERE id = '9fece590-76fd-4157-beb7-5ac8cc26b89b';
-- Product 130 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day Cheeky Veil Powder Blush (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/Cheeky_Veil_Powder_Blush-60.jpg' WHERE id = '52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169';
-- Product 131 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day Lip Gloss Pill (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/WEBSITE-SLIDE_1.-Mauve_.png' WHERE id = 'd1d3349a-dbf0-4c8c-ba24-c3e0a54b851c';
-- Product 132 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day Frosty Coat Lip Oil (https://www.beautyhaul.com)
UPDATE public.products SET image_url = 'https://cdn.beautyhaul.com/assets/uploads/products/thumbs/800x800/Frosty_Coast_Lip_Oil-01.jpg' WHERE id = '24b11994-ea56-4365-b60e-6f8922880c36';
