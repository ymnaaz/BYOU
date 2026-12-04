-- ============================================================================
-- BYOU Supabase Migration 006: Official Product & Per-Shade Images (All Brands)
-- Verified by 6-Layer Validator (HTTPS + HTTP 200 + Pixel Render >=180px + SHA-256 Anti-Dup + Non-Swatch).
-- Safe & idempotent: ONLY updates image_url / shade_image_url by UUID.
-- ============================================================================

-- Product 101 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Glow All Day Liquid Blush (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/1/3129156~1_20260522111322_9344.png?format=jpeg' WHERE id = '1637939e-ac5f-4c51-b9a2-83a85ea4883c';
-- Product 102 [VERIFIED_OFFICIAL_STORE]: Emina - Emina Cheek Lit Pressed Blush (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/3/1/3116794-1.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'cc915f8f-735b-4cdf-bd5d-0f1e2d7c1a12';
-- Product 106 [VERIFIED_OFFICIAL_STORE]: Wardah - Wardah Lightening Fresh BB Tint (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/28/3125729~1_20260702152256_3336.png?format=jpeg' WHERE id = '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7';
-- Product 115 [VERIFIED_OFFICIAL]: Studio Tropik - Studio Tropik DreamSetter Airbrush Cover Cushion (https://studiotropik.com)
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/PDP_CUSHION.jpg?v=1780126015' WHERE id = '7970ed36-28c1-42b0-8625-2959d63b4e1b';
-- Product 116 [VERIFIED_OFFICIAL]: Studio Tropik - Studio Tropik DreamSetter Airbrush Setting Powder (https://studiotropik.com)
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/PDP_SETTING_POWDER.png?v=1782142454' WHERE id = '9846c8c3-8792-4ca5-9ae2-3396c0876bc9';
-- Product 126 [VERIFIED_OFFICIAL]: ESQA - ESQA Goddess Eyeshadow Palette (https://esqacosmetics.com)
UPDATE public.products SET image_url = 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/IC_STEEL_1200x1600_d9ba239b-a304-4b78-bf43-7163cfe39a0a.jpg?v=1682583453' WHERE id = 'fe606df6-d86b-422d-89ff-c1b1321876af';
-- Product 129 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day - RosÃ© All Day Cheeky Flush Liquid Blush (https://guardianindonesia.co.id)
UPDATE public.products SET image_url = 'https://guardianindonesia.co.id/media/catalog/product/17/3125149~1_20250717144317_4713.png?format=jpeg' WHERE id = '9fece590-76fd-4157-beb7-5ac8cc26b89b';

-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 01 Mauve Cloud (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/77/3129152~1_20260522111440_3172.png?format=jpeg' WHERE id = 'e6b8ae1e-cc85-4f9a-8859-55bb0055cc79';
-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 02 Pink Glace (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/70/3129153~1_20260522111355_4327.png?format=jpeg' WHERE id = '7f4d7e1b-a8c2-4bf2-a087-6f278f440298';
-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 03 Rosy Creme (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/62/3129154~1_20260522111416_8628.png?format=jpeg' WHERE id = 'fe243292-08cf-4254-b3f1-f0c6b15b45ed';
-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 04 Berry Beat (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/18/3129155~1_20260522111246_5037.png?format=jpeg' WHERE id = 'aac44509-3576-4a88-b154-8cd4c4ea8401';
-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 05 Coral Pop (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/1/3129156~1_20260522111322_9344.png?format=jpeg' WHERE id = 'b7b7cefb-78fa-49c7-a034-8d59f530a5aa';
-- Shade 101 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Glow All Day Liquid Blush | 06 Nude Bloom (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/84/3129157~1_20260522111200_7220.png?format=jpeg' WHERE id = '6a23f51f-966b-4bac-85e0-673e416f89f9';
-- Shade 102 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Cheek Lit Pressed Blush | 01 Violet Berry (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/7/4/74463748cfc096a4465de0f0186507b3e825b0277459c5b39028a1be02737797.jpeg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '35f8ca61-009d-4c68-972c-985375264548';
-- Shade 102 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Cheek Lit Pressed Blush | 02 Cotton Candy (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/4/b/4b95f90ea33ddd1e0be8afb5eaf192601df2d7bc1e62d49dcf3e51250cb09969.jpeg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '11c420aa-6a88-4340-8173-36f64dde9d16';
-- Shade 102 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Cheek Lit Pressed Blush | 05 Bittersweet (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/3/4/34a1a194509d62ee081ba10d2373347a26cddf0dcb44e358df14008204e67bc8.jpeg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '8d9d28a4-c428-4720-8f83-d9eecd7f436f';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 01 Ruby Diva (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3129770~1_20260807110939_6725.png?format=jpeg' WHERE id = 'f8bb62f7-786b-4caf-98c5-efb50ae34e66';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 02 Cherry Tale (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/14/3129781~1_20260807110954_2399.png?format=jpeg' WHERE id = '57dd55db-e8fe-45f2-8f20-5a197c0f005c';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 03 Shocking Peach (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/80/3129782~1_20260807110912_3114.png?format=jpeg' WHERE id = 'c3b73639-f2c1-4a84-bcfb-1570e1b842e6';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 04 Pinkie Swear (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/42/3129783~1_20260807110927_2250.png?format=jpeg' WHERE id = '9d841a77-034c-4076-b00c-7066812d394a';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 05 Coral Homie (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/43/3129784~1_20260807110844_2258.png?format=jpeg' WHERE id = 'a07beebd-f695-4ad4-8915-5bedd3f642ec';
-- Shade 104 [VERIFIED_OFFICIAL_STORE]: Emina | Emina Fresh Drop Tint | 06 Petal Charm (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3129785~1_20260807110859_2226.png?format=jpeg' WHERE id = '1267dec0-72c8-49b8-a8da-0826939b7d53';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 11C Pink Fair (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/96/3100699~1_20260710183056_5614.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '64613020-bd46-45eb-86a8-900b81359a46';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 21C Shell (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/15/3127130~1_20260710183101_8809.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '82e9fcb1-2fd0-4003-8c30-db5662f5cfe6';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 23W Warm Ivory (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/72/3100711~1_20260710183059_5932.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'e467abd5-12c1-44d7-8d46-c59825d09d54';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 33W Olive Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/84/3100713~1_20260710183054_7406.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '8a252ec6-6662-4a04-9fd1-103f6a193b8c';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 42N Neutral Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/88/3100714~1_20260710183049_9616.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'fb60426c-a0b0-48bb-bd45-b4349f820f67';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 43W Golden Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/66/3100715~1_20260710183051_7019.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'c385f27d-833f-4b52-880b-6a60c984ffe5';
-- Shade 105 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Velvet Powder Foundation | 52N Almond (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/30/3100716~1_20260710183047_6572.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'bbfc0691-061a-46ba-b3b7-44723440aa8d';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 21C Shell (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/28/3123783~1_20260226153457_1406.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '207ba234-8a15-49ca-a6b6-7c1e51a62a3f';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 21W Linen (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/43/3123785~1_20260226153538_9421.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '7028f0f6-7673-424e-b0b8-cd70917860d3';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 22N Light Ivory (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/54/3123784~1_20260226153551_3236.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'd5559402-17bf-4a9b-b0a7-28e284cd4e90';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 23W Warm Ivory (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/72/3123786~1_20260226153528_2963.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'dcc1791b-cfc3-4e19-be9d-e9ce697b4900';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 31W Creme Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/53/3123788~1_20260226153626_2444.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '20599e65-3b61-47f5-8cea-f8cfbbbda520';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 32N Neutral Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/41/3123787~1_20260226153518_4526.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '23fb21e8-52ac-4faa-8a92-b27363f0b632';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 33W Olive Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/15/3123789~1_20260226153613_3591.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '5a1e567a-6f53-4af2-97a4-9f6a3271652c';
-- Shade 107 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit 5D Blur Cloud Cushion | 42N Neutral Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/8/3123790~1_20260226153707_5916.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '4efda6a9-8ea1-48bb-a952-e00ba53e3343';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 11C Pink Fair (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/71/3106034~1_20260226153359_4626.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '130b018d-a2e6-4417-8bf6-00cbb8c0d14a';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 21C Shell (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3123733~1_20260226153325_9385.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '41694295-3b55-4578-8cbe-7265f8f21877';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 21W Linen (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/17/3123734~1_20260226153315_6721.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '71cdc6ab-e24a-4c17-86ae-efb5b76b6618';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 22N Light Ivory (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/87/3106035~1_20260226153412_7544.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'd3034d11-b04e-4e67-8475-7fea5bdbc544';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 23W Warm Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/81/3106036~1_20260226153422_6536.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '877ac07d-b1d4-4cdd-8cae-c51730d5c338';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 31C Parfait (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/74/3123735~1_20260226153254_4870.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'a4e89ccd-b351-49d8-88ee-3306af7183b9';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 31W Creme Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/34/3123736~1_20260226153230_8965.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '933d9901-9562-4512-b113-5a4124dccb7a';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 32N Neutral Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/2/3106037~1_20260226153220_1841.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '7ce18f00-a895-43c8-be48-37aa0782ba3a';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 33W Olive Beige (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/13/3106038~1_20260226153242_4711.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'c29ba7d6-2d25-46f1-8113-7df1c4c80697';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 34W Honey (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/81/3123738~1_20260226153336_9387.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '8fecdcbd-ec7a-47bd-9cd0-89f517db5878';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 41W Olive Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/34/3123737~1_20260226153349_2640.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'b5fd8bf5-ed21-4a29-a044-eff467808069';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 42N Neutral Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/52/3106040~1_20260226153811_1772.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '5eee0434-9c8b-4b6e-830f-2a87033ee4b3';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 43W Golden Sand (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/91/3106039~1_20260226153303_4476.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '5ed6236f-f99d-4c35-96e9-57a58e4252d8';
-- Shade 108 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Colorfit Perfect Glow Cushion | 52N Almond (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/65/3106041~1_20260226153832_8379.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'bcc79518-233e-459d-871c-d35f69d6c352';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 01 Caramel Coat (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/78/3118852~1_20260226153900_9166.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'c58a334b-b0fa-4ce3-9bc2-ab08d66d8af8';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 02 Peach Polish (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/63/3118853~1_20260226153912_3545.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '9105213f-07cc-4c83-a2de-d62f4ac7934c';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 03 Dazzle Maple (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/80/3118854~1_20260226153924_1291.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '3b999b74-030b-40db-b0e6-85fc4ae6648f';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 04 Rosewood Radiance (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/65/3118855~1_20260226153935_8407.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '4897539e-cede-47f6-8d5e-8cf731d588f7';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 05 Glazing Berry (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/77/3118856~1_20260226153947_9434.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '3cdfc94f-9177-4d63-800e-9aebdb7b2d58';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 06 Ruby Sparks (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3118857~1_20260226153952_9836.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'e38d21b7-17d7-4521-a3b1-d43c6d6f0438';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 07 Rouge Flare (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/21/3121124~1_20260226153513_9344.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'dd097ed1-0d9b-4061-9c03-0c30c3d1338e';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 09 Fudgy Toffee (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/48/3121127~1_20260226153622_5764.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'f4dbabdf-24bc-44ea-ba50-5f14efd78729';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 10 Ombre Sheen (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/94/3121128~1_20260226153600_6570.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '8d347ed9-2605-4058-a61d-4f924e42f5d3';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 11 Petal Blush (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/62/3121129~1_20260226153604_1638.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'c36739ab-cc5f-44db-a445-ae6840c57a97';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 13 Pumpkin Drip (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/78/3121131~1_20260226153649_4405.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '65d3ed40-be0f-4777-8ea8-84381e7f0faa';
-- Shade 111 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Glasting Liquid Lip | 18 Mauve Ripple (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/57/3129450~1_20260608124817_7681.png?format=jpeg' WHERE id = '15998086-6058-4b9f-bbee-782272bb5d86';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 01 Solenn (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/53/3129068~1_20260416155300_2747.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '2834fd0e-d79f-4c7e-83cc-f731c0fe5e1e';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 02 Heather (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/29/3129069~1_20260416155226_6994.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '62cad9a8-d4bc-49f7-8335-67868af8957b';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 03 Muse (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/31/3129070~1_20260416155216_4791.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'daf4a7e2-a5e0-487c-9a45-191ce08e1862';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 04 Auburnt (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/90/3129111~1_20260416155251_3723.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'acc31c09-5ca8-4ea4-9225-7382fe9ed285';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 05 Coral (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/84/3129112~1_20260416155308_9515.png?format=jpeg' WHERE id = '5bd63b5e-1370-4b6b-ad8b-cd1877089ec4';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 07 Roselle (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/54/3129114~1_20260416155243_4873.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'dc8f3cc7-213b-4231-bb5c-689279ba3247';
-- Shade 112 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Staylock Lip Matte | 08 Eterna (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/9/3129115~1_20260416155204_4123.png?format=jpeg' WHERE id = 'daaf0f88-c02f-4429-aef3-293eedcea0bb';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 01 Rosemilk Parfait (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/46/3122957~1_20260710182417_9861.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '9750f4d8-ec9a-4a66-8e4f-ea11ab1b2648';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 02 Pink Lemonade (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/43/3122958~1_20260710182406_1456.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '87b62ca3-8567-43cc-bdcd-c2e208e4953e';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 03 Peach CrÃ¨me (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/91/3122959~1_20260710182358_1620.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'cf77d127-bd26-47fe-bbb7-e6de8f83f7d7';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 04 Caramel Brulee (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/22/3122960~1_20260710182333_8003.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'b1c54797-29a7-4caa-aa27-46a235d53835';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 05 Cocoa Melt (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/38/3122961~1_20260710182325_6442.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '5e4cf858-3ffb-40ea-9701-9b2566e2e2aa';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 06 Cherry Gelato (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/15/3122962~1_20260710182317_2774.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '3ab66b29-b7e4-4837-ad0b-7e7d996f2133';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 07 Plum Sorbet (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/74/3122963~1_20260710182349_4041.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = 'fd523de2-04d2-44fe-8ff5-af26f231410e';
-- Shade 113 [VERIFIED_OFFICIAL_STORE]: Wardah | Wardah Moist Dew Tint | 08 Mulberry Shake (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/77/3122964~1_20260710182341_3444.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '8becb1ae-2a68-48b1-979b-4e763bd25f4f';
-- Shade 116 [VERIFIED_OFFICIAL]: Studio Tropik | Studio Tropik DreamSetter Airbrush Setting Powder | Translucent (https://studiotropik.com)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/5b_Translucent_Final_d8e2a6d6-80e7-4a38-b06c-fce1469929c3.png?v=1781101611' WHERE id = '4099eec8-1ff4-4e05-9f35-33870d87cff0';
-- Shade 116 [VERIFIED_OFFICIAL]: Studio Tropik | Studio Tropik DreamSetter Airbrush Setting Powder | Cool (https://studiotropik.com)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/5b_Cool_Final_6680be0e-c200-41b1-8e54-c7159633fde5.png?v=1781101702' WHERE id = 'e1a143d2-e02d-43cd-92fb-fd5f023751e9';
-- Shade 116 [VERIFIED_OFFICIAL]: Studio Tropik | Studio Tropik DreamSetter Airbrush Setting Powder | Neutral (https://studiotropik.com)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/5b_Neutral_Final_e18363f7-fef9-46fc-ab8f-ebfac602db69.png?v=1781101630' WHERE id = 'a45342a9-b9c1-4a61-8faa-0b9d243bc678';
-- Shade 116 [VERIFIED_OFFICIAL]: Studio Tropik | Studio Tropik DreamSetter Airbrush Setting Powder | Warm (https://studiotropik.com)
UPDATE public.shades SET shade_image_url = 'https://cdn.shopify.com/s/files/1/0337/4897/5754/files/5b_Warm_Final_8bad73a3-fbd7-4247-a19f-d3d2453e9076.png?v=1781101721' WHERE id = '4510c361-c40d-4f31-8bb8-5c4d4ed2694c';
-- Shade 121 [VERIFIED_OFFICIAL_STORE]: SOMETHINC | SOMETHINC THE NOBLES Eyeshadow Palette | Vol. 1 Warm Earthy (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/3/1/3113611.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width=' WHERE id = '93050e55-80dc-402d-8774-dadcf4f31f23';
-- Shade 132 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day | RosÃ© All Day Frosty Coat Lip Oil | Strawberry Glaze (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/85/3125245~1_20250717141751_8337.png?format=jpeg' WHERE id = 'a0080f21-d726-4c60-b874-5c23a1ec51a8';
-- Shade 132 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day | RosÃ© All Day Frosty Coat Lip Oil | Watermelon Glaze (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/31/3125249~1_20250717141154_2369.png?format=jpeg' WHERE id = 'db0015fc-5bb2-4e1b-bd76-12d50f2b33b5';
-- Shade 132 [VERIFIED_OFFICIAL_STORE]: RosÃ© All Day | RosÃ© All Day Frosty Coat Lip Oil | Cherry Glaze (https://guardianindonesia.co.id)
UPDATE public.shades SET shade_image_url = 'https://guardianindonesia.co.id/media/catalog/product/39/3125247~1_20250717141557_3765.png?format=jpeg' WHERE id = '1e7accd9-d71e-4f5a-9cc8-5ea1a3128924';