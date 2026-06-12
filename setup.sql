-- ============================================================
-- 曹家小院 — 一键初始化脚本
-- 复制全部内容到 Supabase SQL Editor 执行
-- ============================================================

-- 启用扩展
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================
-- 1. site_config
-- ============================================================
CREATE TABLE IF NOT EXISTS site_config (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  key TEXT UNIQUE NOT NULL,
  value TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 2. milestones — 成长里程碑
-- ============================================================
CREATE TABLE IF NOT EXISTS milestones (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  type TEXT NOT NULL DEFAULT 'custom',
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  date DATE NOT NULL,
  age_days INTEGER,
  age_text TEXT DEFAULT '',
  height_cm NUMERIC,
  weight_kg NUMERIC,
  photo_urls JSONB DEFAULT '[]'::jsonb,
  tags JSONB DEFAULT '[]'::jsonb,
  created_by TEXT NOT NULL DEFAULT 'admin',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_milestones_date ON milestones (date DESC);
CREATE INDEX IF NOT EXISTS idx_milestones_type ON milestones (type);

-- ============================================================
-- 3. letters
-- ============================================================
CREATE TABLE IF NOT EXISTS letters (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  content TEXT NOT NULL DEFAULT '',
  unlock_at_age INTEGER NOT NULL DEFAULT 18,
  unlock_at_date DATE,
  is_unlocked BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 4. time_capsules
-- ============================================================
CREATE TABLE IF NOT EXISTS time_capsules (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  content TEXT NOT NULL DEFAULT '',
  created_by TEXT NOT NULL DEFAULT 'admin',
  unlock_at_date DATE NOT NULL,
  is_unlocked BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 5. family_events
-- ============================================================
CREATE TABLE IF NOT EXISTS family_events (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  type TEXT NOT NULL DEFAULT 'general',
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  date DATE NOT NULL,
  photo_urls JSONB DEFAULT '[]'::jsonb,
  location TEXT DEFAULT '',
  created_by TEXT NOT NULL DEFAULT 'admin',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_family_events_date ON family_events (date DESC);

-- ============================================================
-- 6. photos
-- ============================================================
CREATE TABLE IF NOT EXISTS photos (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT DEFAULT '',
  description TEXT DEFAULT '',
  url_full TEXT NOT NULL,
  url_thumb TEXT NOT NULL,
  width INTEGER DEFAULT 0,
  height INTEGER DEFAULT 0,
  file_size_kb INTEGER DEFAULT 0,
  tags JSONB DEFAULT '[]'::jsonb,
  taken_at DATE DEFAULT now(),
  uploaded_by TEXT NOT NULL DEFAULT 'admin',
  milestone_id UUID REFERENCES milestones(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_photos_taken_at ON photos (taken_at DESC);

-- ============================================================
-- 7. videos
-- ============================================================
CREATE TABLE IF NOT EXISTS videos (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  bilibili_bv TEXT NOT NULL,
  bilibili_embed_url TEXT NOT NULL,
  thumbnail_url TEXT DEFAULT '',
  recorded_at DATE,
  uploaded_by TEXT NOT NULL DEFAULT 'admin',
  milestone_id UUID REFERENCES milestones(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 8. voice_records
-- ============================================================
CREATE TABLE IF NOT EXISTS voice_records (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT DEFAULT '',
  url TEXT NOT NULL,
  duration_sec INTEGER DEFAULT 0,
  recorded_at DATE,
  uploaded_by TEXT NOT NULL DEFAULT 'admin',
  milestone_id UUID REFERENCES milestones(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 9. family_members
-- ============================================================
CREATE TABLE IF NOT EXISTS family_members (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  relation TEXT NOT NULL,
  generation INTEGER NOT NULL DEFAULT 0,
  parent_id UUID REFERENCES family_members(id) ON DELETE SET NULL,
  birth_date DATE,
  avatar_url TEXT DEFAULT '',
  bio TEXT DEFAULT '',
  sort_order INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================================
-- 10. access_log
-- ============================================================
CREATE TABLE IF NOT EXISTS access_log (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  role TEXT NOT NULL,
  action TEXT NOT NULL DEFAULT 'login',
  created_at TIMESTAMPTZ DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_access_log_created ON access_log (created_at DESC);

-- ============================================================
-- RLS 辅助函数
-- ============================================================
CREATE OR REPLACE FUNCTION current_role_from_header()
RETURNS TEXT AS $$
BEGIN
  RETURN COALESCE(
    current_setting('request.header.x_user_role', true),
    'none'
  );
END;
$$ LANGUAGE plpgsql STABLE;

-- ============================================================
-- 启用 RLS
-- ============================================================
ALTER TABLE site_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE letters ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_capsules ENABLE ROW LEVEL SECURITY;
ALTER TABLE family_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE photos ENABLE ROW LEVEL SECURITY;
ALTER TABLE videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE voice_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE family_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE access_log ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- RLS 策略 — site_config
-- ============================================================
DROP POLICY IF EXISTS "site_config_select_all" ON site_config;
CREATE POLICY "site_config_select_all" ON site_config FOR SELECT USING (true);
DROP POLICY IF EXISTS "site_config_admin_write" ON site_config;
CREATE POLICY "site_config_admin_write" ON site_config FOR ALL
  USING (current_role_from_header() = 'admin')
  WITH CHECK (current_role_from_header() = 'admin');

-- ============================================================
-- milestones
-- ============================================================
DROP POLICY IF EXISTS "milestones_select_auth" ON milestones;
CREATE POLICY "milestones_select_auth" ON milestones FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "milestones_insert_auth" ON milestones;
CREATE POLICY "milestones_insert_auth" ON milestones FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "milestones_update_own" ON milestones;
CREATE POLICY "milestones_update_own" ON milestones FOR UPDATE
  USING (current_role_from_header() = 'admin' OR (current_role_from_header() = 'family' AND created_by = 'family'));
DROP POLICY IF EXISTS "milestones_delete_admin" ON milestones;
CREATE POLICY "milestones_delete_admin" ON milestones FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- letters
-- ============================================================
DROP POLICY IF EXISTS "letters_select_auth" ON letters;
CREATE POLICY "letters_select_auth" ON letters FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "letters_insert_admin" ON letters;
CREATE POLICY "letters_insert_admin" ON letters FOR INSERT
  WITH CHECK (current_role_from_header() = 'admin');
DROP POLICY IF EXISTS "letters_update_admin" ON letters;
CREATE POLICY "letters_update_admin" ON letters FOR UPDATE
  USING (current_role_from_header() = 'admin');
DROP POLICY IF EXISTS "letters_delete_admin" ON letters;
CREATE POLICY "letters_delete_admin" ON letters FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- time_capsules
-- ============================================================
DROP POLICY IF EXISTS "capsules_select_auth" ON time_capsules;
CREATE POLICY "capsules_select_auth" ON time_capsules FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "capsules_insert_auth" ON time_capsules;
CREATE POLICY "capsules_insert_auth" ON time_capsules FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "capsules_update_admin" ON time_capsules;
CREATE POLICY "capsules_update_admin" ON time_capsules FOR UPDATE
  USING (current_role_from_header() = 'admin');
DROP POLICY IF EXISTS "capsules_delete_admin" ON time_capsules;
CREATE POLICY "capsules_delete_admin" ON time_capsules FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- family_events
-- ============================================================
DROP POLICY IF EXISTS "events_select_auth" ON family_events;
CREATE POLICY "events_select_auth" ON family_events FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "events_insert_auth" ON family_events;
CREATE POLICY "events_insert_auth" ON family_events FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "events_update_admin" ON family_events;
CREATE POLICY "events_update_admin" ON family_events FOR UPDATE
  USING (current_role_from_header() = 'admin');
DROP POLICY IF EXISTS "events_delete_admin" ON family_events;
CREATE POLICY "events_delete_admin" ON family_events FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- photos
-- ============================================================
DROP POLICY IF EXISTS "photos_select_auth" ON photos;
CREATE POLICY "photos_select_auth" ON photos FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "photos_insert_auth" ON photos;
CREATE POLICY "photos_insert_auth" ON photos FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "photos_delete_admin" ON photos;
CREATE POLICY "photos_delete_admin" ON photos FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- videos
-- ============================================================
DROP POLICY IF EXISTS "videos_select_auth" ON videos;
CREATE POLICY "videos_select_auth" ON videos FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "videos_insert_auth" ON videos;
CREATE POLICY "videos_insert_auth" ON videos FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "videos_delete_admin" ON videos;
CREATE POLICY "videos_delete_admin" ON videos FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- voice_records
-- ============================================================
DROP POLICY IF EXISTS "voice_select_auth" ON voice_records;
CREATE POLICY "voice_select_auth" ON voice_records FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "voice_insert_auth" ON voice_records;
CREATE POLICY "voice_insert_auth" ON voice_records FOR INSERT
  WITH CHECK (current_role_from_header() IN ('admin', 'family'));
DROP POLICY IF EXISTS "voice_delete_admin" ON voice_records;
CREATE POLICY "voice_delete_admin" ON voice_records FOR DELETE
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- family_members
-- ============================================================
DROP POLICY IF EXISTS "members_select_auth" ON family_members;
CREATE POLICY "members_select_auth" ON family_members FOR SELECT
  USING (current_role_from_header() IN ('admin', 'family', 'relative'));
DROP POLICY IF EXISTS "members_write_admin" ON family_members;
CREATE POLICY "members_write_admin" ON family_members FOR ALL
  USING (current_role_from_header() = 'admin')
  WITH CHECK (current_role_from_header() = 'admin');

-- ============================================================
-- access_log
-- ============================================================
DROP POLICY IF EXISTS "log_insert_all" ON access_log;
CREATE POLICY "log_insert_all" ON access_log FOR INSERT WITH CHECK (true);
DROP POLICY IF EXISTS "log_select_admin" ON access_log;
CREATE POLICY "log_select_admin" ON access_log FOR SELECT
  USING (current_role_from_header() = 'admin');

-- ============================================================
-- 创建 Storage 存储桶（照片）
-- ============================================================
-- 注意：Storage 存储桶需要在 Supabase 面板手动创建
-- 进入 Storage → New Bucket → 名称填 "photos" → 勾选 "public"

-- ============================================================
-- 插入初始配置
-- ============================================================
DELETE FROM site_config WHERE key IN ('admin_password_hash','family_password_hash','relative_password_hash','child_name','child_birth_date');

INSERT INTO site_config (key, value) VALUES
  ('admin_password_hash', 'ed053874ca199cc53e11c9f4aeaeccd07da652d1c19e3cbdbad5fd9fadba2532'),
  ('family_password_hash', '6ecf763ff6e7cef7b47e6611e1bf76fe2608a2e32a97b2d88b083ae1d8d02c82'),
  ('relative_password_hash', '56ad45e9eb25f9ceb4a1063e54385d5be140f09fdfe50d69f3492148247f3991'),
  ('child_name', '八喜'),
  ('child_birth_date', '2026-12-01');

-- ============================================================
-- 插入初始家族成员
-- ============================================================
INSERT INTO family_members (name, relation, generation, sort_order) VALUES
  ('爸爸', 'father', 0, 1),
  ('妈妈', 'mother', 0, 2),
  ('八喜', 'child', -1, 3);
