# 曹家小院 — 家庭成长记录网站

记录宝宝从出生到成人的每一刻。

## 项目结构

```
family-website/
  index.html      ← 主程序（单文件，HTML+CSS+JS全部内联）
  schema.sql      ← Supabase 数据库建表语句
  manifest.json   ← PWA 清单（手机可安装到主屏幕）
  sw.js           ← Service Worker（离线缓存）
  README.md       ← 本文件
```

## 首次部署步骤

### 1. Supabase 数据库设置

1. 登录 [supabase.com](https://supabase.com) 进入你的项目
2. 打开 SQL Editor
3. 复制 `schema.sql` 的全部内容，粘贴并执行
4. 执行以下 SQL 设置初始密码和宝宝信息：

```sql
-- 替换密码为你的真实密码（之后可在管理面板修改）
-- 以下密码为示例，请修改！
INSERT INTO site_config (key, value) VALUES
  ('admin_password_hash', '管理员密码的SHA-256哈希'),
  ('family_password_hash', '家人密码的SHA-256哈希'),
  ('relative_password_hash', '亲戚密码的SHA-256哈希'),
  ('child_name', '宝宝的名字'),
  ('child_birth_date', '2026-06-15');
```

### 2. 获取初始密码哈希值

在浏览器控制台运行：
```javascript
crypto.subtle.digest('SHA-256', new TextEncoder().encode('你的密码'))
  .then(h => Array.from(new Uint8Array(h)).map(b => b.toString(16).padStart(2,'0')).join(''))
  .then(console.log)
```

### 3. 修改 Supabase 连接信息

编辑 `index.html`，将页面顶部的 `SUPABASE_URL` 和 `SUPABASE_KEY` 改为你自己的 Supabase 项目信息。

### 4. 部署到 Vercel

1. 在 GitHub 创建仓库 `family-website`
2. 推送本项目文件：
```bash
git init
git add .
git commit -m "曹家小院 初始版本"
git remote add origin https://github.com/你的用户名/family-website.git
git push -u origin main
```
3. 打开 [vercel.com](https://vercel.com)，导入 GitHub 仓库
4. 自动部署完成

### 5. 绑定域名

1. 在 Vercel 项目 Settings > Domains 添加 `caojiayu.com`
2. 在域名 DNS 添加 CNAME 记录指向 `cname.vercel-dns.com`

## 使用方法

### 三级密码

| 角色 | 权限 |
|------|------|
| 管理员（爸爸）| 全部操作：增删改查 + 管理面板 + 导出备份 |
| 家人（老婆/孩子）| 添加内容、查看所有公开内容 |
| 亲戚 | 仅查看公开内容 |

### 手机使用

- 浏览器打开网址 → 添加到主屏幕 → 像 App 一样使用
- 随手记：点右下角 **+** 按钮，30秒完成一条记录

## 备份策略

1. **自动备份**：每7天自动备份到浏览器 localStorage
2. **手动导出**：管理面板 → 导出备份（下载 Markdown + JSON）
3. **建议**：每月导出一次，保存到电脑和移动硬盘

## 年度维护清单

- [ ] 导出备份 ZIP，存到移动硬盘
- [ ] 检查 Supabase 免费额度使用情况
- [ ] 更新域名续费
- [ ] 测试三种密码是否正常
- [ ] 测试 B站视频嵌入是否正常

## 技术栈

- 前端：纯 HTML/CSS/JS（零框架依赖）
- 后端：Supabase (PostgreSQL REST API)
- 认证：SHA-256 密码哈希
- 存储：Supabase Storage (照片WebP压缩)
- 视频：B站 iframe 嵌入
- 部署：Vercel
