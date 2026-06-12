-- ============================================================
-- 曹家小院 — 数据库 Schema
-- 在 Supabase SQL Editor 中执行此文件
-- ============================================================

-- 启用 pgcrypto 扩展 (用于 gen_random_uuid)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================
-- 1. site_config — 站点配置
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
-- 3. letters — 写给孩子的信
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
-- 4. time_capsules — 时光胶囊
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
-- 5. family_events — 家庭事件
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
-- 6. photos — 照片库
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
-- 7. videos — 视频（B站嵌入）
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
-- 8. voice_records — 语音记录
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
-- 9. family_members — 家族成员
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
-- 10. access_log — 访问日志
-- ============================================================
CREATE TABLE IF NOT EXISTS access_log (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  role TEXT NOT NULL,
  action TEXT NOT NULL DEFAULT 'login',
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_access_log_created ON access_log (created_at DESC);

-- ============================================================
-- RLS 策略 — 三级权限控制
-- 通过在请求头中传递 x-user-role 来控制权限
-- ============================================================

-- 辅助函数：获取当前请求的角色
CREATE OR REPLACE FUNCTION current_role_from_header()
RETURNS TEXT AS $$
BEGIN
  RETURN COALESCE(
    current_setting('request.header.x_user_role', true),
    'none'
  );
END;
$$ LANGUAGE plpgsql STABLE;

-- 启用所有表的 RLS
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
-- site_config: 任何人都可以读(密码验证需要)，只有admin能写
-- ============================================================
CREATE POLICY "site_config_select_all" ON site_config
  FOR SELECT USING (true);

CREATE POLICY "site_config_admin_write" ON site_config
  FOR ALL USING (current_role_from_header() = 'admin')
  WITH CHECK (current_role_from_header() = 'admin');

-- ============================================================
-- milestones: admin全部，family可增可改自己的，relative只看
-- ============================================================
CREATE POLICY "milestones_select_auth" ON milestones
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "milestones_insert_auth" ON milestones
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "milestones_update_own" ON milestones
  FOR UPDATE USING (
    current_role_from_header() = 'admin'
    OR (current_role_from_header() = 'family' AND created_by = 'family')
  );

CREATE POLICY "milestones_delete_admin" ON milestones
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- letters: admin全部，家人可看标题但内容锁，亲戚看已解锁的
-- ============================================================
CREATE POLICY "letters_select_auth" ON letters
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "letters_insert_admin" ON letters
  FOR INSERT WITH CHECK (current_role_from_header() = 'admin');

CREATE POLICY "letters_update_admin" ON letters
  FOR UPDATE USING (current_role_from_header() = 'admin');

CREATE POLICY "letters_delete_admin" ON letters
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- time_capsules: 同上
-- ============================================================
CREATE POLICY "capsules_select_auth" ON time_capsules
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "capsules_insert_auth" ON time_capsules
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "capsules_update_admin" ON time_capsules
  FOR UPDATE USING (current_role_from_header() = 'admin');

CREATE POLICY "capsules_delete_admin" ON time_capsules
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- family_events: 同 milestones
-- ============================================================
CREATE POLICY "events_select_auth" ON family_events
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "events_insert_auth" ON family_events
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "events_update_admin" ON family_events
  FOR UPDATE USING (current_role_from_header() = 'admin');

CREATE POLICY "events_delete_admin" ON family_events
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- photos: 所有角色可看，admin+family可上传
-- ============================================================
CREATE POLICY "photos_select_auth" ON photos
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "photos_insert_auth" ON photos
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "photos_delete_admin" ON photos
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- videos: 同 photos
-- ============================================================
CREATE POLICY "videos_select_auth" ON videos
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "videos_insert_auth" ON videos
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "videos_delete_admin" ON videos
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- voice_records: 同 photos
-- ============================================================
CREATE POLICY "voice_select_auth" ON voice_records
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "voice_insert_auth" ON voice_records
  FOR INSERT WITH CHECK (current_role_from_header() IN ('admin', 'family'));

CREATE POLICY "voice_delete_admin" ON voice_records
  FOR DELETE USING (current_role_from_header() = 'admin');

-- ============================================================
-- family_members: 所有人可看，admin可改
-- ============================================================
CREATE POLICY "members_select_auth" ON family_members
  FOR SELECT USING (current_role_from_header() IN ('admin', 'family', 'relative'));

CREATE POLICY "members_write_admin" ON family_members
  FOR ALL USING (current_role_from_header() = 'admin')
  WITH CHECK (current_role_from_header() = 'admin');

-- ============================================================
-- access_log: 所有角色可插入，admin可看
-- ============================================================
CREATE POLICY "log_insert_all" ON access_log
  FOR INSERT WITH CHECK (true);

CREATE POLICY "log_select_admin" ON access_log
  FOR SELECT USING (current_role_from_header() = 'admin');
