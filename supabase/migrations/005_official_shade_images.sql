-- ============================================================================
-- BYOU Supabase Migration 005: Verified Official & Retailer Product/Shade Images
-- Verified by HTTP 200 + Content-Type image/* + Anti-Duplication check.
-- Safe & idempotent: ONLY updates image_url / shade_image_url by UUID.
-- ============================================================================

-- Product 114: Studio Tropik - Studio Tropik Foundcealer 2 in 1 Foundation & Concealer [https://studiotropik.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/PDP_FOUNDCEALER.png?v=1782142404' WHERE id = '9840080a-f0c5-45fa-80c9-070355e4fba5';
-- Product 117: Studio Tropik - Studio Tropik Hybrid Concealer [https://studiotropik.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/PDP_CONCEALER.jpg?v=1780126132' WHERE id = 'ed129e85-99f8-4639-9a1f-c75a62901036';
-- Product 118: MOP - MOP Cover Age High Coverage Creamy Concealer [https://motherofpearl.id]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/SLIDE1.jpg?v=1781076031' WHERE id = '4ebd807a-1952-47b4-9567-438d595dac71';
-- Product 119: MOP - MOP Unbothered Demi-Matte Cushion [https://motherofpearl.id]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/SLIDE_1_-_COVER_1.jpg?v=1791529742' WHERE id = 'd7c87a62-e124-4d8a-b20d-d0cfa355d1dc';
-- Product 122: ESQA - ESQA Minimalist Blurring Serum Skin Tint SPF 35 PA++ [https://esqacosmetics.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SKINTINT_-_CUSTARD.jpg?v=1729660025' WHERE id = '8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af';
-- Product 123: ESQA - ESQA Flawless Liquid Concealer [https://esqacosmetics.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/custard_3eda7abe-a648-459e-a1e4-1aac5c3dfe1b.jpg?v=1636354046' WHERE id = '71808004-a9b7-4ea4-aaf9-418b03436c19';
-- Product 124: ESQA - ESQA Flawless Cushion Serum SPF 50+ PA+++ [https://esqacosmetics.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/SATIN_CUSHION_-_CUSTARD.jpg?v=1729660086' WHERE id = '948510e7-db10-4d9e-9fbd-85cc870ae065';
-- Product 125: ESQA - ESQA Wonder Crush Serum Liquid Blush [https://esqacosmetics.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/liquidblush_flirty.jpg?v=1701090137' WHERE id = '39df4a73-4e0e-4890-9dac-bbb286b96208';
-- Product 126: ESQA - ESQA Goddess Eyeshadow Palette [https://esqacosmetics.com]
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/peach_swatch.jpg?v=1682583453' WHERE id = 'fe606df6-d86b-422d-89ff-c1b1321876af';

-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N00
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer_N00_77194ce1-cf3b-4652-aff6-124518a88530.jpg?v=1746689896' WHERE id = '620fe58c-1c03-49b8-8a77-ff9c4a7f2060';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | NC01
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer_NC01_2695d582-39c5-4168-84fb-1f2c5cfe131e.jpg?v=1746689896' WHERE id = '6d203f7c-0d42-4e0b-865d-5def96283aed';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N01
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-01_16bc29f3-6691-4278-80df-6760e7517dec.jpg?v=1746689896' WHERE id = '280d6953-f707-48c0-b73f-c6f5d16b1872';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N02
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-02_4bb4b378-2d67-4ea6-9760-6e60ffe5f2c5.jpg?v=1746689896' WHERE id = '1dbbad83-aecd-43ba-9aa6-c801f0a2ff3e';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | W02
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-03_7612590d-f1aa-4291-863d-2e529fc71709.jpg?v=1746689896' WHERE id = 'aebcef76-d9aa-4709-adb3-741e17558df6';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N03
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-04_d3bbb2d7-c0aa-41ab-a86a-4e261af7e660.jpg?v=1746689896' WHERE id = '52fca256-d679-4229-b224-677a75b9e4c2';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | O03
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-05_d11854aa-6f80-4936-9a3e-ec1b87861a8e.jpg?v=1746689896' WHERE id = '51f5f6d2-0742-4b5e-9d35-b8a318f6537c';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | NC04
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-06_d8713842-53d9-4244-99ef-6b37a267aaa2.jpg?v=1746689896' WHERE id = 'f911d63b-61a6-4117-869b-04e7ba1a7ab3';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N04
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-07_519ff625-a3d2-4591-b7d7-bc9aafed4992.jpg?v=1746689896' WHERE id = '4adb9607-b87e-415c-ad21-be22638fde97';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | O04
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-08_cfdb4e53-9ea1-4dc6-8ea5-6274e878d688.jpg?v=1746689896' WHERE id = '5b420a30-a032-41d0-8f5c-129695746e2b';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | W04
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-09_6e60b8ce-949d-4cbe-9a5b-d435aaa2200b.jpg?v=1746689896' WHERE id = 'c669a713-ef7e-4093-af30-b6df611cfebc';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | NC4.5
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer_NC4.5_00363b57-4120-459c-bc0e-6e1b2df0cd94.jpg?v=1746689896' WHERE id = '0d051ab5-7a06-4ca9-9ce3-464e38cae620';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | NC05
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-10_4b3716e1-3a09-4bec-a2f2-8c28ecc1cd7d.jpg?v=1746689896' WHERE id = '59311e91-fb97-4598-a605-0c7f0e028e95';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N05
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-11_7be18acf-6b82-4f10-ad50-c2e5d6321867.jpg?v=1746689896' WHERE id = '3c154f66-d90d-467c-b298-c81956bb6dbc';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | W05
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-12_19cdf704-8368-456b-bf37-7019c6a2123c.jpg?v=1746689896' WHERE id = 'ef8e7728-6e55-48fa-a8ab-17a38d308a65';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N06
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-13_25fc7db8-bf08-4c2e-85d8-d3155d7f2ea5.jpg?v=1746689896' WHERE id = 'bd5d1400-7796-428a-808a-105965129633';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | W06
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-14_29af9a1a-a498-4ee4-b10a-b05c99cbc751.jpg?v=1746689896' WHERE id = 'b5c160b8-71fc-429e-8eb3-6a1520f8a47a';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N07
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-15_f5b5ce83-c101-4b3a-b23d-a62832abf920.jpg?v=1746689896' WHERE id = '313213aa-be33-43aa-8b95-23cc1c9c50f8';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | W08
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-16_bc1c6264-1f85-4e6f-ae02-f740e6f9885f.jpg?v=1746689896' WHERE id = '9837ad4f-cc3f-4b18-a85b-2ffd3da7eaa3';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Foundcealer 2 in 1 Foundation & Concealer | N12
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/Packshot_Foundcealer-17_5068e0d6-67d1-418e-8a98-54be9ccb726b.jpg?v=1746689896' WHERE id = 'b2603bfe-041e-45b9-bca4-f7ece2a29716';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Fair
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_FAIR.jpg?v=1768664577' WHERE id = 'fd4391f0-714d-4aed-8d62-0d025f9064f6';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Light
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_LIGHT.jpg?v=1768664662' WHERE id = 'c729cfaa-c1fd-465d-b00e-f6654c58afa6';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Light-Medium
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_LIGHT_MEDIUM_37a04e84-73d2-4956-8250-860b3a495834.jpg?v=1768664693' WHERE id = 'aaf1970c-b1c4-4ecd-86c6-5c7295d7fce8';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Light-Medium (Olive)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_LIGHT_MEDIUM_OLIVE.jpg?v=1768664724' WHERE id = 'c9df09ce-4da2-4f10-be14-a7b80cbc999d';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Medium
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_MEDIUM_25fb9eaa-dc9e-40b8-84d5-28caa9aa330c.jpg?v=1768664752' WHERE id = '8fe73a87-2773-412d-a603-53917c607af2';
-- Shade (VERIFIED_OFFICIAL): Studio Tropik | Studio Tropik Hybrid Concealer | Deep (Peach)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/CONCEALER_ECOMM_KATALOG_DEEP_PEACH.jpg?v=1768664781' WHERE id = 'c78eaa57-5f91-4e02-b61e-3c649c4878ef';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | C10 Pearl
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT2C10-PEARL.jpg?v=1781076031' WHERE id = '973633bc-ac0d-4e44-8952-fee5de0fe696';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | N10 Lace
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT1N10-LACE.jpg?v=1781076031' WHERE id = '3aaa5177-4537-429c-b6e6-be7545ddfd3b';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | W10 Camel
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT3W10-CAMEL.jpg?v=1781076031' WHERE id = 'bb7ea400-0eca-44ce-b9b9-955045e4558e';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | W11 Shell
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT4W11-SHELL.jpg?v=1781076032' WHERE id = '45b933d9-edc2-4413-b3c7-ee798220562b';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | W20 Cinnamon
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT6W20-CINNAMON.jpg?v=1781076031' WHERE id = '8ea40f80-5fe2-4301-9a2c-16015e1857dc';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | N21 Eclair
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT5N21-ECLAIR.jpg?v=1781076031' WHERE id = 'e73bd4be-7deb-4c1b-be85-37c60dc5d5e5';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Cover Age High Coverage Creamy Concealer | N30 Tuscan
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT7N30-TUSCAN.jpg?v=1781076031' WHERE id = '504a2608-2629-4147-8d36-7fefa0c55568';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | C00 Porcelain
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT1_0ba812c8-31cc-4e0c-8d5b-aac8fbc5db7f.jpg?v=1782285469' WHERE id = '84b0dd9a-aefd-4624-af9b-33544d97b343';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | C10 Silk
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT2_e79cc2b2-a2b7-445a-89c5-fd45b9658a8e.jpg?v=1782285469' WHERE id = '3caab08c-903e-4ef2-9a71-e55cb6d8e892';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | N00 Milk
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT3_aa52065b-6d82-446a-9b0b-fe5c9b20f318.jpg?v=1782285469' WHERE id = '6d0420a4-972c-4f66-938f-67aca95e7793';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | N10 Oat
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT4_1784b621-cedd-4948-9614-b675007b5ef0.jpg?v=1782285469' WHERE id = 'bcefafd2-0815-4573-b985-db61233402c9';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | N15 Pearl
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT5.jpg?v=1782285470' WHERE id = 'a42c667b-fb53-4304-8e10-f7ff61f10f1a';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | N20 Cashmere
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT6.jpg?v=1782285469' WHERE id = '3c1d68ed-9919-40bb-9854-1bfc923e0236';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | W05 Chiffon
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT7.jpg?v=1782285470' WHERE id = 'ef5bf3f1-005e-49f7-8040-457cfaae262d';
-- Shade (VERIFIED_OFFICIAL): MOP | MOP Unbothered Demi-Matte Cushion | W10 Lace
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0669/7395/8388/files/VARIANT8.jpg?v=1782285469' WHERE id = '3e887ed2-1723-4414-92fb-334e35db5a7a';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Cheeky Wink
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/liquidblush_cheeky.jpg?v=1701090161' WHERE id = '7f6c58b5-e1ad-40f3-846b-395e5b4115a4';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Icons Only
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/liquidblush_icon_1e8518bd-3da9-45a0-8aa5-5391054d192a.jpg?v=1701090174' WHERE id = '23aac221-2b9d-42e8-9514-ba9abc222230';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Flirty Summer
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/liquidblush_flirty.jpg?v=1701090137' WHERE id = '2a66f3f0-190f-4824-b2d5-faf06f3497ed';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Saucy Style
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/liquidblush_saucy.jpg?v=1701090146' WHERE id = '6ae56e58-37af-4fc4-bfc1-0425275f20f8';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Love Struck
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/LQ_BLUSH_LOVE_STRUCK.jpg?v=1731075904' WHERE id = 'aa58dc70-a1e8-48df-9b46-b03a174a4335';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Wonder Crush Serum Liquid Blush | Spring Fling
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/LQ_BLUSH_SRING_FLING_0252426a-c3ec-401e-b9bc-0ea097c9dcb8.jpg?v=1731075944' WHERE id = 'bea3a7e6-8b37-46fa-a87c-94f8089c5721';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Goddess Eyeshadow Palette | Goldie Goddess
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/IC_GOLDIE_1200x1600_98916d45-090b-4c7f-acdb-af6758e2224f.jpg?v=1682583453' WHERE id = '2b51fbe8-4aae-464d-a1ed-21966337c5b1';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Goddess Eyeshadow Palette | Steel Goddess
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/IC_STEEL_1200x1600_d9ba239b-a304-4b78-bf43-7163cfe39a0a.jpg?v=1682583453' WHERE id = 'acce370d-da9b-4afb-8af4-b23996642fe4';
-- Shade (VERIFIED_OFFICIAL): ESQA | ESQA Goddess Eyeshadow Palette | Mauve Goddess
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/IC_MAUVE_1200x1600_04cf7f75-3690-4d96-9bd9-3f2b33814611.jpg?v=1682583453' WHERE id = 'aedfa2e6-f8a8-4b16-88b1-08da678151be';
