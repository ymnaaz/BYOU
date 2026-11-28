-- ==========================================================
-- DATA SEEDER LENGKAP PRODUK & SHADE UNTUK COCOKIN
-- Mendukung Multi-Skin Tone (misal: Medium, Deep) & Multi-Personal Color (misal: Warm Autumn, Warm Spring)
-- ==========================================================

-- Opsional: Hapus kolom stok jika sebelumnya sudah pernah dibuat di Supabase
ALTER TABLE produk DROP COLUMN IF EXISTS stok;

-- 1. Bersihkan data dummy lama (opsional, jika ingin refresh katalog)
-- DELETE FROM shade;
-- DELETE FROM produk;

-- 2. INSERT SEMUA PRODUK (Tanpa Stok)
INSERT INTO produk (id_produk, nama_produk, brand, kategori, deskripsi, harga, purchase_url, gambar) VALUES
(101, 'Emina Glow All Day Liquid Blush', 'Emina', 'Blush', 'Liquid blush ringan tahan lama memberikan rona segar bercahaya alami sepanjang hari.', 38400, 'https://id.shp.ee/Jt1QFZyr', 'blush.png'),
(102, 'Emina Cheek Lit Pressed Blush', 'Emina', 'Blush', 'Blush padat bertekstur halus dengan pigmentasi buildable untuk rona pipi segar.', 46500, 'https://id.shp.ee/mEbEojDG', 'blush.png'),
(103, 'Emina Glosszilla Lightweight Lip Jelly Vinyl', 'Emina', 'Lip Product', 'Lip vinyl ringan dengan kilau juicy jelly tahan lama tanpa rasa lengket.', 54096, 'https://id.shp.ee/2wBgH8rJ', 'lip_cream.png'),
(104, 'Emina Fresh Drop Tint', 'Emina', 'Lip Product', 'Lip tint berair yang menyegarkan dengan warna pigmented dan hidrasi tahan seharian.', 50000, 'https://id.shp.ee/Mft2CRSd', 'lip_cream.png'),
(105, 'Wardah Colorfit Velvet Powder Foundation', 'Wardah', 'Complexion', 'Kombinasi foundation dan bedak dengan SkinMatch Technology yang menyatu sempurna.', 68500, 'https://id.shp.ee/3YoQHi6i', 'foundation.png'),
(106, 'Wardah Lightening Fresh BB Tint', 'Wardah', 'Complexion', 'BB Tint ringan dengan coverage natural dan perlindungan optimal untuk kulit glowing cerah.', 35950, 'https://id.shp.ee/PyqUuG33', 'foundation.png'),
(107, 'Wardah Colorfit 5D Blur Cloud Cushion', 'Wardah', 'Complexion', 'Cushion bertekstur seringan awan dengan efek pori tersamarkan seketika hingga 18 jam.', 159000, 'https://id.shp.ee/CScANT6i', 'foundation.png'),
(108, 'Wardah Colorfit Perfect Glow Cushion', 'Wardah', 'Complexion', 'Cushion radiant finish dengan glow alami sehat tanpa kilap minyak berlebih.', 159000, 'https://id.shp.ee/CScANT6i', 'foundation.png'),
(109, 'Wardah Colorfit HD Blurify Loose Powder', 'Wardah', 'Complexion', 'Bedak tabur halus dengan oil control tinggi dan efek soft-focus blur pori-pori.', 82500, 'https://id.shp.ee/fy3aYWc9', 'foundation.png'),
(110, 'Wardah Exclusive Eyeshadow Palette', 'Wardah', 'Eye Makeup', 'Kombinasi warna eyeshadow pigmented matte dan shimmer yang mudah dibaurkan.', 102505, 'https://id.shp.ee/z4fiBdt4', 'eyeshadow.png'),
(111, 'Wardah Glasting Liquid Lip', 'Wardah', 'Lip Product', 'Lip coat berteknologi glass finish transferproof dengan kilau kaca menawan.', 97000, 'https://id.shp.ee/uEPMcZK6', 'lip_cream.png'),
(112, 'Wardah Staylock Lip Matte', 'Wardah', 'Lip Product', 'Lip matte ringan tahan transfer hingga 16 jam dengan rasa nyaman di bibir.', 89000, 'https://id.shp.ee/34xQG2ok', 'lip_cream.png'),
(113, 'Wardah Moist Dew Tint', 'Wardah', 'Lip Product', 'Lip tint berformula dewy melembapkan bibir kering dengan rona bibir sehat plum.', 62990, 'https://id.shp.ee/66Z4fa4L', 'lip_cream.png'),
(114, 'Studio Tropik Foundcealer 2 in 1 Foundation & Concealer', 'Studio Tropik', 'Complexion', 'Formula 2-in-1 hybrid alas bedak sekaligus concealer dengan coverage tinggi.', 153000, 'https://id.shp.ee/hc5jnvj3', 'foundation.png'),
(115, 'Studio Tropik DreamSetter Airbrush Cover Cushion', 'Studio Tropik', 'Complexion', 'Cushion cover tahan keringat dengan hasil halus bagai disemprot airbrush.', 150500, 'https://id.shp.ee/G9BkPcgQ', 'foundation.png'),
(116, 'Studio Tropik DreamSetter Airbrush Setting Powder', 'Studio Tropik', 'Complexion', 'Bedak pengunci makeup micro-fine yang mengontrol sebum seharian.', 167000, 'https://id.shp.ee/fRj5b7AP', 'foundation.png'),
(117, 'Studio Tropik Hybrid Concealer', 'Studio Tropik', 'Complexion', 'Concealer perawatan kulit yang menyamarkan noda hitam dan lingkaran mata seketika.', 101575, 'https://id.shp.ee/oGnqcfEx', 'foundation.png'),
(118, 'MOP Cover Age High Coverage Creamy Concealer', 'MOP', 'Complexion', 'Concealer creamy berdaya tutup sangat tinggi yang tahan crack seharian.', 125300, 'https://id.shp.ee/uLD5y1jg', 'foundation.png'),
(119, 'MOP Unbothered Demi-Matte Cushion', 'MOP', 'Complexion', 'Cushion demi-matte dengan formula skin-loving yang memberikan complexion mulus tanpa beban.', 151900, 'https://id.shp.ee/odhiEerQ', 'foundation.png'),
(120, 'SECONDATE Saturn Return Eyeshadow Palette X SARA ROBERT', 'SECONDATE', 'Eye Makeup', 'Palette eyeshadow bernuansa kosmik serbaguna dengan pigmentasi intens.', 299000, 'https://id.shp.ee/1Va2ZYrF', 'eyeshadow.png'),
(121, 'SOMETHINC THE NOBLES Eyeshadow Palette', 'SOMETHINC', 'Eye Makeup', 'Palette 12 warna buttery smooth untuk riasan mata glamor maupun harian.', 174000, 'https://id.shp.ee/GVqdiHv7', 'eyeshadow.png'),
(122, 'ESQA Minimalist Blurring Serum Skin Tint SPF 35 PA++', 'ESQA', 'Complexion', 'Skin tint serum ringan merawat kelembapan sambil menyamarkan noda wajah.', 189000, 'https://id.shp.ee/nXMmDMhP', 'foundation.png'),
(123, 'ESQA Flawless Liquid Concealer', 'ESQA', 'Complexion', 'Concealer favorit bertekstur cair lembut dengan daya tutup tinggi tanpa patchy.', 109000, 'https://id.shp.ee/os5jh2hg', 'foundation.png'),
(124, 'ESQA Flawless Cushion Serum SPF 50+ PA+++', 'ESQA', 'Complexion', 'Cushion mewah berkandungan serum aktif untuk kulit glowing sehat terlindungi sinar UV.', 229000, 'https://id.shp.ee/Lgz7Fdz7', 'foundation.png'),
(125, 'ESQA Wonder Crush Serum Liquid Blush', 'ESQA', 'Blush', 'Liquid blush berpadu serum melembapkan pipi dengan pigmentasi rona pipi berseri.', 125000, 'https://id.shp.ee/ZX3TLzo6', 'blush.png'),
(126, 'ESQA Goddess Eyeshadow Palette', 'ESQA', 'Eye Makeup', 'Palette eyeshadow legendaris 9 warna dengan kombinasi finish matte, satin, dan glitter.', 235000, 'https://id.shp.ee/osKiVZh4', 'eyeshadow.png'),
(127, 'Rosé All Day The Realest Lightweight Skin Tint', 'Rosé All Day', 'Complexion', 'Skin tint super ringan dengan anti-polusi dan hasil complexion second-skin alami.', 159000, 'https://id.shp.ee/ppGDTW5h', 'foundation.png'),
(128, 'Rosé All Day The Realest Airyfit Glow Cushion', 'Rosé All Day', 'Complexion', 'Cushion seringan udara dengan pantulan glow segar tanpa rasa lengket.', 132300, 'https://id.shp.ee/eWoPN6cF', 'foundation.png'),
(129, 'Rosé All Day Cheeky Flush Liquid Blush', 'Rosé All Day', 'Blush', 'Rona pipi cair lembut yang mudah diratakan dan menyatu alami di atas makeup.', 78500, 'https://id.shp.ee/3QZz6joL', 'blush.png'),
(130, 'Rosé All Day Cheeky Veil Powder Blush', 'Rosé All Day', 'Blush', 'Powder blush seringan sutra dengan partikel halus yang tidak mempertegas tekstur kulit.', 48999, 'https://id.shp.ee/bW4KkFru', 'blush.png'),
(131, 'Rosé All Day Lip Gloss Pill', 'Rosé All Day', 'Lip Product', 'Lip gloss bernutrisi vitamin E dengan efek plumping bibir montok berkilau.', 129000, 'https://id.shp.ee/BhK4G1a8', 'lip_cream.png'),
(132, 'Rosé All Day Frosty Coat Lip Oil', 'Rosé All Day', 'Lip Product', 'Minyak bibir pendingin dengan aroma manis buah yang mengunci kelembapan bibir seketika.', 52000, 'https://id.shp.ee/Bf1QdcYX', 'lip_cream.png')
ON CONFLICT (id_produk) DO UPDATE SET 
    nama_produk = EXCLUDED.nama_produk,
    brand = EXCLUDED.brand,
    kategori = EXCLUDED.kategori,
    deskripsi = EXCLUDED.deskripsi,
    harga = EXCLUDED.harga,
    purchase_url = EXCLUDED.purchase_url,
    gambar = EXCLUDED.gambar;

-- 3. INSERT SEMUA SHADE BESERTA MULTI SKIN TONE & MULTI PERSONAL COLOR
INSERT INTO shade (id_produk, nama_shade, kode_warna, skin_tone, undertone, personal_color) VALUES
-- Emina Glow All Day Liquid Blush (101)
(101, '01 Mauve Cloud', '#C48A96', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(101, '02 Pink Glace', '#E5989B', 'Light, Medium', 'Cool', 'Cool Summer'),
(101, '03 Rosy Creme', '#D88A8A', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(101, '04 Berry Beat', '#9C3D61', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),
(101, '05 Coral Pop', '#E2725B', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(101, '06 Nude Bloom', '#C98A72', 'Medium, Deep', 'Warm', 'Warm Autumn'),

-- Emina Cheek Lit Pressed Blush (102)
(102, '01 Violet Berry', '#9F496E', 'Medium, Deep', 'Cool', 'Cool Winter'),
(102, '02 Cotton Candy', '#F7A8B8', 'Light, Medium', 'Cool', 'Cool Summer'),
(102, '03 Cherry Blossoms', '#EE828E', 'Light, Medium', 'Neutral', 'Cool Summer, Warm Spring'),
(102, '04 Sugarcone', '#EAA27C', 'Light, Medium', 'Warm', 'Warm Spring'),
(102, '05 Bittersweet', '#C46B55', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(102, '06 Marshmallow Candy', '#F29F8D', 'Light, Medium', 'Warm', 'Warm Spring'),

-- Emina Glosszilla Lightweight Lip Jelly Vinyl (103)
(103, '01 Redwood', '#8A3324', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(103, '02 Tangerine', '#E05A36', 'Light, Medium', 'Warm', 'Warm Spring'),
(103, '03 Peach Chill', '#DD7964', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(103, '04 Giving Mocca', '#834F44', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(103, '05 Demure Petal', '#C77977', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(103, '06 Rosy Era', '#BD586C', 'Light, Medium', 'Cool', 'Cool Summer'),
(103, '07 Pink Aesthetic', '#CE4978', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(103, '08 Mauve Math', '#7E4255', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),
(103, 'Ombre Cool Tone', '#9C335B', 'Light, Medium, Deep', 'Cool', 'Cool Summer, Cool Winter'),
(103, 'Ombre Warm Tone', '#B8452D', 'Light, Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),
(103, 'Ombre Viral', '#A84C42', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Warm Spring, Cool Summer, Cool Winter'),
(103, 'It Girl Ombre', '#914349', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Cool Summer'),

-- Emina Fresh Drop Tint (104)
(104, '01 Ruby Diva', '#9B1B30', 'Medium, Deep', 'Cool', 'Cool Winter'),
(104, '02 Cherry Tale', '#BA283F', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(104, '03 Shocking Peach', '#E86658', 'Light, Medium', 'Warm', 'Warm Spring'),
(104, '04 Pinkie Swear', '#DB5A7C', 'Light, Medium', 'Cool', 'Cool Summer'),
(104, '05 Coral Homie', '#D65745', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(104, '06 Petal Charm', '#A64B44', 'Medium, Deep', 'Neutral', 'Warm Autumn'),

-- Wardah Colorfit Velvet Powder Foundation (105)
(105, '11C Pink Fair', '#F4D4C5', 'Light', 'Cool', 'Cool Summer'),
(105, '21C Shell', '#ECC5B4', 'Light, Medium', 'Cool', 'Cool Summer'),
(105, '22N Light Ivory', '#E9CDB7', 'Light', 'Neutral', 'Warm Spring, Cool Summer'),
(105, '23W Warm Ivory', '#E3BF9E', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(105, '31W Creme Beige', '#DCB391', 'Medium', 'Warm', 'Warm Autumn'),
(105, '32N Neutral Beige', '#D8B191', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(105, '33W Olive Beige', '#CBA27E', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(105, '41W Olive Sand', '#BF9570', 'Deep', 'Warm', 'Warm Autumn'),
(105, '42N Neutral Sand', '#B9906F', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(105, '43W Golden Sand', '#AF845D', 'Deep', 'Warm', 'Warm Autumn'),
(105, '52N Almond', '#9C6F4F', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- Wardah Lightening Fresh BB Tint (106)
(106, '01 Neutral Fair', '#F3D5C3', 'Light', 'Neutral', 'Warm Spring, Cool Summer'),
(106, '02 Light Ivory', '#E8C5A8', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(106, '03 Warm Ivory', '#DCB695', 'Medium', 'Warm', 'Warm Autumn'),
(106, '04 Natural Beige', '#CCA380', 'Medium, Deep', 'Neutral', 'Warm Autumn'),

-- Wardah Colorfit 5D Blur Cloud Cushion (107)
(107, '11C Pink Fair', '#F4D4C5', 'Light', 'Cool', 'Cool Summer'),
(107, '21C Shell', '#ECC5B4', 'Light, Medium', 'Cool', 'Cool Summer'),
(107, '21W Linen', '#E9C8A8', 'Light, Medium', 'Warm', 'Warm Spring'),
(107, '22N Light Ivory', '#E9CDB7', 'Light', 'Neutral', 'Warm Spring, Cool Summer'),
(107, '23W Warm Ivory', '#E3BF9E', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(107, '31W Creme Beige', '#DCB391', 'Medium', 'Warm', 'Warm Autumn'),
(107, '32N Neutral Beige', '#D8B191', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(107, '33W Olive Beige', '#CBA27E', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(107, '41W Olive Sand', '#BF9570', 'Deep', 'Warm', 'Warm Autumn'),
(107, '42N Neutral Sand', '#B9906F', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(107, '43W Golden Sand', '#AF845D', 'Deep', 'Warm', 'Warm Autumn'),
(107, '52N Almond', '#9C6F4F', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- Wardah Colorfit Perfect Glow Cushion (108)
(108, '11C Pink Fair', '#F4D4C5', 'Light', 'Cool', 'Cool Summer'),
(108, '21C Shell', '#ECC5B4', 'Light, Medium', 'Cool', 'Cool Summer'),
(108, '21W Linen', '#E9C8A8', 'Light, Medium', 'Warm', 'Warm Spring'),
(108, '22N Light Ivory', '#E9CDB7', 'Light', 'Neutral', 'Warm Spring, Cool Summer'),
(108, '23W Warm Beige', '#E0BC9A', 'Medium', 'Warm', 'Warm Autumn'),
(108, '31C Parfait', '#DCAE9E', 'Medium', 'Cool', 'Cool Summer'),
(108, '31W Creme Beige', '#DCB391', 'Medium', 'Warm', 'Warm Autumn'),
(108, '32N Neutral Beige', '#D8B191', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(108, '33W Olive Beige', '#CBA27E', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(108, '34W Honey', '#C49871', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(108, '41W Olive Sand', '#BF9570', 'Deep', 'Warm', 'Warm Autumn'),
(108, '42N Neutral Sand', '#B9906F', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(108, '43W Golden Sand', '#AF845D', 'Deep', 'Warm', 'Warm Autumn'),
(108, '52N Almond', '#9C6F4F', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- Wardah Colorfit HD Blurify Loose Powder (109)
(109, '00 Translucent', '#FFFFFF', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Warm Spring, Cool Summer, Cool Winter'),
(109, '22N Light Ivory', '#E9CDB7', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(109, '23W Warm Ivory', '#E3BF9E', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(109, '32N Neutral Beige', '#D8B191', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Summer'),
(109, '43W Golden Sand', '#AF845D', 'Medium, Deep', 'Warm', 'Warm Autumn'),

-- Wardah Exclusive Eyeshadow Palette (110)
(110, '01 Sunset Brown', '#A05C38', 'Light, Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),
(110, '02 Rose Glow', '#BF6778', 'Light, Medium, Deep', 'Cool', 'Cool Summer, Cool Winter'),

-- Wardah Glasting Liquid Lip (111)
(111, '01 Caramel Coat', '#BC6C4F', 'Light, Medium', 'Warm', 'Warm Autumn, Warm Spring'),
(111, '02 Peach Polish', '#DD7E67', 'Light, Medium', 'Warm', 'Warm Spring'),
(111, '03 Dazzle Maple', '#9F4A34', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(111, '04 Rosewood Radiance', '#AC5754', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(111, '05 Glazing Berry', '#7F2F43', 'Medium, Deep', 'Cool', 'Cool Winter'),
(111, '06 Ruby Sparks', '#A02534', 'Light, Medium, Deep', 'Cool', 'Cool Winter'),
(111, '07 Rouge Flare', '#B23A2B', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(111, '08 Plush Pome', '#AD3B54', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(111, '09 Fudgy Toffee', '#7D473B', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(111, '10 Ombre Sheen', '#CC7566', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(111, '11 Petal Blush', '#C56B77', 'Light, Medium', 'Cool', 'Cool Summer'),
(111, '12 Shine Sorbet', '#D1586F', 'Light, Medium', 'Cool', 'Cool Summer'),
(111, '13 Pumpkin Drip', '#C75D3C', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(111, '14 Latte Lacquer', '#8A5344', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(111, '15 Blossom Veil', '#C97A7B', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(111, '18 Mauve Ripple', '#884D5D', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),

-- Wardah Staylock Lip Matte (112)
(112, '01 Solenn', '#A75F51', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(112, '02 Heather', '#BA5F71', 'Light, Medium', 'Cool', 'Cool Summer'),
(112, '03 Muse', '#783547', 'Medium, Deep', 'Cool', 'Cool Winter'),
(112, '04 Auburnt', '#8C3B2F', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(112, '05 Coral', '#CE5F4B', 'Light, Medium', 'Warm', 'Warm Spring'),
(112, '06 Pome', '#98253A', 'Light, Medium, Deep', 'Cool', 'Cool Winter'),
(112, '07 Roselle', '#B55365', 'Light, Medium', 'Cool', 'Cool Summer'),
(112, '08 Eterna', '#86433C', 'Medium, Deep', 'Warm', 'Warm Autumn'),

-- Wardah Moist Dew Tint (113)
(113, '01 Rosemilk Parfait', '#C77A7C', 'Light, Medium', 'Neutral', 'Cool Summer, Warm Spring'),
(113, '02 Pink Lemonade', '#DE6881', 'Light, Medium', 'Cool', 'Cool Summer'),
(113, '03 Peach Crème', '#E07560', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(113, '04 Caramel Brulee', '#9C5845', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(113, '05 Cocoa Melt', '#7D463B', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(113, '06 Cherry Gelato', '#A92437', 'Light, Medium, Deep', 'Cool', 'Cool Winter'),
(113, '07 Plum Sorbet', '#782C40', 'Medium, Deep', 'Cool', 'Cool Winter'),
(113, '08 Mulberry Shake', '#6F3446', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),

-- Studio Tropik Foundcealer (114)
(114, 'N00', '#F7E1D2', 'Light', 'Neutral', 'Cool Summer, Warm Spring'),
(114, 'NC01', '#F2D7C2', 'Light', 'Cool', 'Cool Summer'),
(114, 'N01', '#EED2BA', 'Light', 'Neutral', 'Cool Summer, Warm Spring'),
(114, 'N02', '#E7C8AF', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(114, 'W02', '#E8C6A5', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(114, 'N03', '#DFBEA3', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(114, 'O03', '#DBB79B', 'Medium', 'Warm', 'Warm Autumn'),
(114, 'NC04', '#D4AE92', 'Medium', 'Cool', 'Cool Summer, Cool Winter'),
(114, 'N04', '#CEAA8E', 'Medium, Deep', 'Neutral', 'Warm Autumn'),
(114, 'O04', '#C9A385', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(114, 'W04', '#C69E7F', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(114, 'NC4.5', '#C0997B', 'Medium, Deep', 'Cool', 'Cool Winter'),
(114, 'NC05', '#B89073', 'Deep', 'Cool', 'Cool Winter'),
(114, 'N05', '#B38B6E', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(114, 'W05', '#AE8567', 'Deep', 'Warm', 'Warm Autumn'),
(114, 'N06', '#A47B5E', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(114, 'W06', '#9E7457', 'Deep', 'Warm', 'Warm Autumn'),
(114, 'N07', '#92684D', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),
(114, 'W08', '#885E43', 'Deep', 'Warm', 'Warm Autumn'),
(114, 'N12', '#724933', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- Studio Tropik DreamSetter Setting Powder (116)
(116, 'Translucent', '#FFFFFF', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Warm Spring, Cool Summer, Cool Winter'),
(116, 'Cool', '#F2D6DC', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(116, 'Neutral', '#DECBB8', 'Medium, Deep', 'Neutral', 'Warm Autumn, Cool Summer'),
(116, 'Warm', '#DCBE9B', 'Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),

-- Studio Tropik Hybrid Concealer (117)
(117, 'Fair', '#F6DFD0', 'Light', 'Neutral', 'Cool Summer, Warm Spring'),
(117, 'Light', '#EFCFBA', 'Light', 'Warm', 'Warm Spring'),
(117, 'Light-Medium', '#E4C2A9', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(117, 'Light-Medium (Olive)', '#DEC09E', 'Medium', 'Warm', 'Warm Autumn'),
(117, 'Medium', '#D5B396', 'Medium', 'Warm', 'Warm Autumn'),
(117, 'Deep (Peach)', '#BF9374', 'Deep', 'Warm', 'Warm Autumn'),

-- MOP Cover Age Creamy Concealer (118)
(118, 'C10 Pearl', '#F3D4C4', 'Light', 'Cool', 'Cool Summer'),
(118, 'N10 Lace', '#ECCBB3', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(118, 'W10 Camel', '#E3BF9F', 'Medium', 'Warm', 'Warm Autumn'),
(118, 'W11 Shell', '#DEC1A4', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),
(118, 'W20 Cinnamon', '#CCA17E', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(118, 'N21 Eclair', '#C59C7A', 'Medium', 'Neutral', 'Warm Autumn'),
(118, 'N30 Tuscan', '#A87C5B', 'Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- MOP Unbothered Demi-Matte Cushion (119)
(119, 'C00 Porcelain', '#F6D9CD', 'Light', 'Cool', 'Cool Summer, Cool Winter'),
(119, 'C10 Silk', '#F0CFBF', 'Light', 'Cool', 'Cool Summer'),
(119, 'N00 Milk', '#EED3BE', 'Light', 'Neutral', 'Cool Summer, Warm Spring'),
(119, 'N10 Oat', '#E6C9B0', 'Light, Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(119, 'N15 Pearl', '#DEC0A5', 'Medium', 'Neutral', 'Warm Autumn, Cool Summer'),
(119, 'N20 Cashmere', '#D7B79B', 'Medium', 'Neutral', 'Warm Autumn'),
(119, 'W05 Chiffon', '#E8C7A5', 'Light', 'Warm', 'Warm Spring'),
(119, 'W10 Lace', '#DFBC99', 'Light, Medium', 'Warm', 'Warm Spring, Warm Autumn'),

-- SECONDATE Saturn Return Eyeshadow Palette (120)
(120, 'Cosmic Palette', '#8C4D38', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Cool Winter'),

-- SOMETHINC THE NOBLES Eyeshadow Palette (121)
(121, 'Vol. 1 Warm Earthy', '#B06138', 'Light, Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),
(121, 'Vol. 2 Cool Mauve & Berry', '#8A4F65', 'Light, Medium, Deep', 'Cool', 'Cool Summer, Cool Winter'),

-- ESQA Wonder Crush Serum Liquid Blush (125)
(125, 'Cheeky Wink', '#E38271', 'Light, Medium', 'Warm', 'Warm Spring'),
(125, 'Icons Only', '#E57B94', 'Light, Medium', 'Cool', 'Cool Summer'),
(125, 'Flirty Summer', '#D66453', 'Light, Medium, Deep', 'Warm', 'Warm Spring, Warm Autumn'),
(125, 'Saucy Style', '#BA5448', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(125, 'Love Struck', '#A83B5E', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),
(125, 'Spring Fling', '#EE8D7A', 'Light, Medium', 'Warm', 'Warm Spring'),

-- ESQA Goddess Eyeshadow Palette (126)
(126, 'Bronze Goddess', '#9E5B37', 'Light, Medium, Deep', 'Warm', 'Warm Autumn'),
(126, 'Pink Goddess', '#CC7788', 'Light, Medium, Deep', 'Cool', 'Cool Summer'),
(126, 'Peach Goddess', '#D9755F', 'Light, Medium, Deep', 'Warm', 'Warm Spring, Warm Autumn'),
(126, 'Goldie Goddess', '#B58540', 'Light, Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),
(126, 'Steel Goddess', '#616371', 'Light, Medium, Deep', 'Cool', 'Cool Winter'),
(126, 'Mauve Goddess', '#865166', 'Light, Medium, Deep', 'Cool', 'Cool Summer, Cool Winter'),

-- Rosé All Day Cheeky Flush Liquid Blush (129)
(129, 'Summer Crush', '#E87D65', 'Light, Medium', 'Warm', 'Warm Spring'),
(129, 'Dear Diary', '#E2869C', 'Light, Medium', 'Cool', 'Cool Summer'),
(129, 'Pink Serenade', '#DA6381', 'Light, Medium', 'Cool', 'Cool Summer, Cool Winter'),
(129, 'Autumn Breeze', '#B85848', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(129, 'Ma Chérie', '#9B2A44', 'Medium, Deep', 'Cool', 'Cool Winter'),
(129, 'Love Letter', '#D37372', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(129, 'Picture Perfect', '#AF5445', 'Medium, Deep', 'Warm', 'Warm Autumn'),

-- Rosé All Day Lip Gloss Pill (131)
(131, 'Chill Pill', '#B86D5F', 'Light, Medium, Deep', 'Warm', 'Warm Autumn, Warm Spring'),
(131, 'Joy Pill', '#DA685E', 'Light, Medium', 'Warm', 'Warm Spring'),
(131, 'Glow Pill', '#C77579', 'Light, Medium', 'Neutral', 'Warm Spring, Cool Summer'),
(131, 'Posh Pill', '#994459', 'Medium, Deep', 'Cool', 'Cool Winter, Cool Summer'),
(131, 'Thrill Pill', '#9B2E3D', 'Light, Medium, Deep', 'Cool', 'Cool Winter'),
(131, 'Spill The Tea', '#854D46', 'Medium, Deep', 'Warm', 'Warm Autumn'),

-- Rosé All Day Frosty Coat Lip Oil (132)
(132, 'Strawberry Glaze', '#E85B7A', 'Light, Medium', 'Cool', 'Cool Summer'),
(132, 'Watermelon Glaze', '#EE6560', 'Light, Medium', 'Warm', 'Warm Spring'),
(132, 'Cherry Glaze', '#9E243B', 'Medium, Deep', 'Cool', 'Cool Winter'),
(132, 'Chocolate Glaze', '#824E43', 'Medium, Deep', 'Warm', 'Warm Autumn'),
(132, 'Vanilla Gleam', '#F7E4D0', 'Light, Medium, Deep', 'Neutral', 'Warm Autumn, Warm Spring, Cool Summer, Cool Winter');
