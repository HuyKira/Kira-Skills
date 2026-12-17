# Kira-Skills

Kho tổng hợp các **AI Agent Skills** do [HuyKira](https://github.com/HuyKira) xây dựng, dùng để tự động hóa quy trình lập trình, dựng môi trường phát triển và triển khai dự án trên **Google Antigravity**, **Codex**, **Cursor**, **Claude Code** và các agent hỗ trợ chuẩn `SKILL.md`.

## Danh sách skills

| Tên skill | Mô tả | Nền tảng | Tài liệu |
| :--- | :--- | :--- | :--- |
| `kira-ai-api` | Hướng dẫn tích hợp **Kira AI API** (OpenAI Chat/Responses, Anthropic Messages, Vision, tạo & sửa ảnh, tạo video Veo/Seedance, Text-to-Speech, Web Search và User Management API) cho Node.js, PHP, Python và WordPress. | Đa nền tảng | [SKILL.md](./skills/kira-ai-api/SKILL.md) |
| `kiraai-remotion-video` | Quy trình dựng video quảng cáo chất lượng cao bằng **Remotion (React)** kết hợp giọng thuyết minh AI từ **Kira AI TTS** (`kira-3.0-flash-tts`), gồm chuyển đổi PCM sang WAV, tính timing/frame, hiệu ứng Ken Burns và render MP4. | Đa nền tảng | [SKILL.md](./skills/kiraai-remotion-video/SKILL.md) |
| `local-wordpress-site` | Tự động tạo website WordPress mới nhất ở local với tên miền riêng (VD: `abc.com`), chạy bằng Homebrew **Nginx + PHP-FPM + MySQL + SSL local (`mkcert`)** — không cần XAMPP, MAMP, LocalWP hay Docker. | macOS (Homebrew) | [SKILL.md](./skills/local-wordpress-site/SKILL.md) |

## Hướng dẫn cài đặt

### Cách 1: Cài nhanh bằng `npx skills` (khuyên dùng)

```bash
npx skills add HuyKira/Kira-Skills
```

### Cách 2: Clone về máy và cài thủ công

```bash
git clone https://github.com/HuyKira/Kira-Skills.git
```

Sau đó symlink (hoặc copy) toàn bộ hoặc từng skill bạn muốn dùng vào thư mục skills của công cụ tương ứng (thay `<ten-skill>` bằng `kira-ai-api`, `kiraai-remotion-video`, `local-wordpress-site`, ...):

- **Google Antigravity (toàn cục)**:
  ```bash
  ln -s "$(pwd)/Kira-Skills/skills/<ten-skill>" ~/.gemini/config/skills/<ten-skill>
  ```
- **Codex / Cursor (toàn cục)**:
  ```bash
  ln -s "$(pwd)/Kira-Skills/skills/<ten-skill>" ~/.agents/skills/<ten-skill>
  ```
- **Claude Code (toàn cục)**:
  ```bash
  ln -s "$(pwd)/Kira-Skills/skills/<ten-skill>" ~/.claude/skills/<ten-skill>
  ```
- **Theo từng dự án (workspace)**:
  ```bash
  mkdir -p .agents/skills
  cp -R Kira-Skills/skills/<ten-skill> .agents/skills/
  ```

## Ví dụ sử dụng

### Tích hợp Kira AI API (`kira-ai-api`)

Khi cần viết code gọi API của [Kira AI](https://kiraai.vn) trong dự án Node.js, PHP, Python hoặc WordPress, chỉ cần nhắn với AI:

> *"Viết service Node.js gọi Kira AI Chat streaming kèm usage và tạo ảnh bằng model kira-3.0-image"*

> *"Tích hợp Kira AI Text-to-Speech và tạo video Seedance 2.0 vào backend Python giúp mình"*

AI sẽ tự áp dụng đúng Base URL (`https://kiraai.vn/api/v1`), chuẩn xác thực (`Authorization: Bearer` / `x-api-key`), cấu trúc payload cho Chat/Responses/Messages, Vision, Image Edit, Video polling (Veo & Seedance), TTS, Web Search và User Quota API.

### Dựng video quảng cáo với Remotion và Kira AI TTS (`kiraai-remotion-video`)

Khi cần tạo video giới thiệu sản phẩm bằng Remotion kèm giọng đọc thuyết minh AI từ [Kira AI](https://kiraai.vn), chỉ cần nhắn với AI:

> *"Tạo video quảng cáo 4 phân cảnh bằng Remotion cho tính năng mới, dùng Kira AI TTS giọng Orus tốc độ 1.15x"*

AI sẽ tự động thiết lập script sinh file giọng nói `.wav` từ API `kira-3.0-flash-tts`, tính toán thời lượng frame kèm khoảng nghỉ 2 giây cuối mỗi phân cảnh, áp dụng hiệu ứng chuyển động (Ken Burns, phân tầng `z-index`, ảnh full bleed) và hướng dẫn render ra file `.mp4`.

### Tạo website WordPress local (`local-wordpress-site`)

Sau khi cài skill, chỉ cần nhắn trong khung chat với AI:

> *"Tạo website wordpress mới với tên miền abc.com"*

Hoặc tùy chỉnh tài khoản quản trị ngay trong câu lệnh:

> *"Tạo website wordpress mới với tên miền demo.com, user admin, pass matkhau123"*

AI sẽ tự động thực hiện:
1. Kiểm tra và khởi chạy `mysql`, `php` (PHP-FPM), `nginx` và `mkcert` qua Homebrew.
2. Tải WordPress mới nhất vào `~/PROJECT/<tên-miền>`.
3. Tạo database MySQL, sinh `wp-config.php` đầy đủ security salts, cài sẵn tài khoản admin và permalink `/%postname%/`.
4. Cấp chứng chỉ SSL local cho `<tên-miền>` + `www.<tên-miền>` và tạo Virtual Host Nginx chạy HTTPS/HTTP2.
5. Trả về đúng 1 lệnh `sudo` để bạn kích hoạt `/etc/hosts` (IPv4 + IPv6), tin cậy chứng chỉ SSL trong macOS Keychain và khởi động lại Nginx.

## Cấu trúc thư mục

```text
Kira-Skills/
├── README.md
├── .gitignore
└── skills/
    ├── kira-ai-api/
    │   └── SKILL.md
    ├── kiraai-remotion-video/
    │   └── SKILL.md
    └── local-wordpress-site/
        ├── SKILL.md
        └── scripts/
            ├── create-wp-site.sh
            └── activate-domain.sh
```

## Quy ước khi thêm skill mới

Mỗi skill mới được đặt trong thư mục riêng tại `skills/<ten-skill>/` theo cấu trúc chuẩn:

```text
skills/<ten-skill>/
├── SKILL.md          # Bắt buộc: frontmatter (name, description) + quy trình thực hiện
├── scripts/          # Tùy chọn: script thực thi (bash, python, node...)
├── references/       # Tùy chọn: tài liệu tham khảo chi tiết
└── examples/         # Tùy chọn: mẫu cấu hình hoặc ví dụ
```

Khi thêm skill mới:
1. Đặt tên thư mục dạng chữ thường, nối bằng dấu gạch ngang (`kebab-case`), trùng với trường `name` trong `SKILL.md`.
2. Không hardcode đường dẫn cá nhân, mật khẩu hay API key trong `SKILL.md` và `scripts/`.
3. Cập nhật thêm một dòng vào bảng **Danh sách skills** trong [README.md](./README.md).
