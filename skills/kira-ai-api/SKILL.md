---
name: kira-ai-api
description: Hướng dẫn tích hợp Kira AI API (OpenAI Chat/Responses, Anthropic Messages, Vision, tạo và chỉnh sửa ảnh, tạo video Veo/Seedance, Text-to-Speech, Web Search và User Management API) vào các dự án Node.js, PHP, Python và WordPress. Sử dụng skill này khi cần viết code gọi API của Kira AI.
---

# 🤖 Kira AI API integration skill

Skill này cung cấp các tiêu chuẩn kết nối, cấu trúc payload, danh sách endpoint thực tế và các mẫu code tối ưu (Node.js, PHP, Python, WordPress) để lập trình viên và AI coding agent tích hợp dịch vụ **Kira AI** chính xác vào mọi hệ thống.

---

## 🎯 Khi nào nên sử dụng skill này

- Khi dự án cần tích hợp **Chat / Assistant / Tool calling / Streaming** qua chuẩn OpenAI (`chat/completions`, `responses`) hoặc chuẩn Anthropic (`messages`).
- Khi dự án cần **phân tích hình ảnh (Vision / Multimodal)**.
- Khi dự án cần **tạo ảnh (Text-to-Image)** hoặc **chỉnh sửa/biến đổi ảnh (Image-to-Image, multipart `/images/edits`)**.
- Khi dự án cần **tạo video ngắn từ văn bản hoặc ảnh/video tham chiếu** (Kira Video / Veo và Seedance 2.0 / 2.5).
- Khi dự án cần **chuyển văn bản thành giọng nói (Text-to-Speech)** tiếng Việt chuẩn phòng thu.
- Khi dự án cần **tìm kiếm web cho AI agent (`POST /api/v1/tools/search`)** hoặc **tra cứu số dư, hạn mức ngày, lịch sử tiêu dùng (`/api/v1/user/*`)**.

---

## 🔑 Thông tin API & xác thực

- **Base URL chính thức**: `https://kiraai.vn/api/v1` *(cũng hỗ trợ alias ngắn `https://kiraai.vn/v1`)*
- **Phương thức xác thực** (hỗ trợ cả 2 chuẩn header):
  ```http
  Authorization: Bearer YOUR_KIRA_API_KEY
  ```
  hoặc (tiện cho Anthropic SDK / Claude Code):
  ```http
  x-api-key: YOUR_KIRA_API_KEY
  ```
- **Response headers & thông tin billing (tùy chọn)**:
  - `X-Kira-Billing-Source`: nguồn trừ phí thực tế của request (`free`, `package`, `wallet`, hoặc `kira_tokens`).
  - `X-Kira-Package-Name`: tên gói token/request đã áp dụng (URL-encoded, chỉ có khi `source === "package"`).
  - Khi gọi streaming với `stream_options: { include_usage: true }`, chunk cuối trước `[DONE]` sẽ chứa cả `usage` và object `kira_billing`.

### 📋 Tra cứu danh sách model (khuyến nghị gọi động)

Hệ thống Kira AI hiện có hơn **130+ model** (bao gồm dòng Kira và các model đối tác GPT, Claude, DeepSeek, Qwen, GLM, Kimi, Seedance, OpenModel Images...). Không nên hardcode cố định toàn bộ danh sách model — hãy truy vấn `GET https://kiraai.vn/api/v1/models` để lấy đầy đủ `id`, `type`, `is_free`, `price_input_vnd`, `price_output_vnd`, `discount_percent`, `input_limit`, `output_limit`, `input_limit_unit` và `video_config`.

Một số model tiêu biểu thường dùng:

| Model ID | Loại | Ghi chú sử dụng |
| :--- | :--- | :--- |
| **`kira-mini-1.0`** | `chat` | Model miễn phí, đa năng cho hội thoại cơ bản (áp dụng hạn mức free hàng ngày). |
| **`kira-3.5-flash`** | `chat` | Model mặc định tốc độ cao, hỗ trợ Vision, Streaming, Tool calling. |
| **`kira-3.5-pro`** | `chat` | Tối ưu lập trình chuyên sâu và suy luận phức tạp. |
| **`kira-auto`** | `chat` | Tự động định tuyến thông minh, khuyên dùng cho Codex / IDE. |
| **`kira-3.0-image`** / **`kira-2.0-image`** | `image` | Tạo ảnh (Text-to-Image) và biến đổi ảnh (Image-to-Image), trả `b64_json`. |
| **`kira-3.0-video`** / **`kira-3.0-video-flash`** | `video` | Tạo video LRO (Veo/Kira), poll tại `/videos/operations/:id`, trả `data[0].b64_json`. |
| **`seedance-2.0-mini`** / **`seedance-2.0-fast`** / **`seedance-2.0-pro`** / **`seedance-2.5`** | `video` | Tạo video thế hệ mới (480p–4K, 4–30s, có `audio`, `first_frame`/`last_frame`, `reference_videos`), trả `url` & `content_url`. |
| **`kira-3.0-flash-tts`** / **`kira-2.0-flash-tts`** | `audio` | Chuyển văn bản thành giọng đọc (TTS) chuẩn OpenAI tại `/audio/speech`. |

> **Lưu ý chọn đúng endpoint theo `type`:**
> - `chat` → `POST /api/v1/chat/completions`, `POST /api/v1/responses`, hoặc `POST /api/v1/messages`
> - `image` → `POST /api/v1/images/generations` hoặc `POST /api/v1/images/edits`
> - `video` → `POST /api/v1/videos/generations` (hoặc `POST /api/v1/videos`)
> - `audio` → `POST /api/v1/audio/speech`

---

## 💻 Mẫu code tích hợp

### 1. Chat completions (OpenAI-compatible — Node.js)

Hỗ trợ đầy đủ `stream`, `stream_options: { include_usage: true }`, `tools`, `tool_choice`, `response_format`.

```javascript
/**
 * Gọi Kira AI Chat Completions API (hỗ trợ cả non-stream và SSE stream kèm usage/kira_billing)
 */
async function callKiraAIChat(apiKey, {
  messages,
  model = 'kira-3.5-flash',
  stream = false,
  temperature = 0.7,
  max_tokens = 4096,
  baseUrl = 'https://kiraai.vn/api/v1'
}) {
  const payload = {
    model,
    messages,
    stream,
    temperature,
    max_tokens,
    ...(stream ? { stream_options: { include_usage: true } } : {})
  };

  const response = await fetch(`${baseUrl}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${apiKey}`
    },
    body: JSON.stringify(payload)
  });

  if (!response.ok) {
    const errorData = await response.json().catch(() => ({}));
    throw new Error(errorData.error?.message || `API Error Status: ${response.status}`);
  }

  // Nguồn tính phí từ header: free | package | wallet | kira_tokens
  const billingSource = response.headers.get('X-Kira-Billing-Source');

  if (stream) {
    const reader = response.body.getReader();
    const decoder = new TextDecoder('utf-8');
    let buffer = '';
    let fullText = '';
    let usage = null;
    let kiraBilling = null;

    while (true) {
      const { done, value } = await reader.read();
      if (done) break;

      buffer += decoder.decode(value, { stream: true });
      const lines = buffer.split('\n');
      buffer = lines.pop();

      for (const line of lines) {
        const trimmed = line.trim();
        if (!trimmed || !trimmed.startsWith('data: ')) continue;

        const dataStr = trimmed.substring(6);
        if (dataStr === '[DONE]') continue;

        try {
          const parsed = JSON.parse(dataStr);
          const chunkText = parsed.choices?.[0]?.delta?.content;
          if (chunkText) {
            fullText += chunkText;
            process.stdout.write(chunkText);
          }
          if (parsed.usage) usage = parsed.usage;
          if (parsed.kira_billing) kiraBilling = parsed.kira_billing;
        } catch {
          // Bỏ qua dòng SSE chưa hoàn chỉnh
        }
      }
    }
    return { content: fullText, usage, billingSource, kiraBilling };
  }

  const data = await response.json();
  return {
    content: data.choices?.[0]?.message?.content || '',
    usage: data.usage || null,
    billingSource
  };
}
```

---

### 2. Anthropic Messages API (`POST /api/v1/messages`) & OpenAI Responses API (`POST /api/v1/responses`)

#### Dùng chuẩn Anthropic Messages (tương thích `@anthropic-ai/sdk` và Claude Code)

```javascript
const res = await fetch('https://kiraai.vn/api/v1/messages', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'x-api-key': 'YOUR_KIRA_API_KEY',
    'anthropic-version': '2023-06-01'
  },
  body: JSON.stringify({
    model: 'kira-3.5-flash',
    max_tokens: 4096,
    system: 'Bạn là trợ lý lập trình chuyên nghiệp.',
    messages: [
      { role: 'user', content: 'Viết hàm debounce bằng TypeScript.' }
    ]
  })
});
const data = await res.json();
console.log(data.content?.[0]?.text);
```

#### Dùng chuẩn OpenAI Responses API (tương thích Codex CLI & OpenAI SDK mới)

```javascript
import OpenAI from 'openai';

const client = new OpenAI({
  baseURL: 'https://kiraai.vn/api/v1',
  apiKey: 'YOUR_KIRA_API_KEY'
});

const response = await client.responses.create({
  model: 'kira-auto',
  input: 'Giải thích ngắn gọn event loop trong Node.js.'
});
console.log(response.output_text);
```

---

### 3. PHP / WordPress (sử dụng `wp_remote_post`)

```php
/**
 * Gọi Kira AI Chat API trong WordPress
 */
function wp_call_kira_ai_chat( $prompt, $api_key, $system_msg = 'Bạn là chuyên gia SEO viết bài', $model = 'kira-3.5-flash', $base_url = 'https://kiraai.vn' ) {
    $endpoint = rtrim( $base_url, '/' ) . '/api/v1/chat/completions';

    $messages = [];
    if ( ! empty( $system_msg ) ) {
        $messages[] = [ 'role' => 'system', 'content' => $system_msg ];
    }
    $messages[] = [ 'role' => 'user', 'content' => $prompt ];

    $response = wp_remote_post( $endpoint, [
        'headers' => [
            'Content-Type'  => 'application/json',
            'Authorization' => 'Bearer ' . $api_key,
        ],
        'body'    => wp_json_encode( [
            'model'       => $model,
            'messages'    => $messages,
            'stream'      => false,
            'temperature' => 0.7,
        ] ),
        'timeout' => 90,
    ] );

    if ( is_wp_error( $response ) ) {
        return $response;
    }

    $data = json_decode( wp_remote_retrieve_body( $response ), true );
    if ( isset( $data['error'] ) ) {
        return new WP_Error( 'kira_ai_error', $data['error']['message'] ?? 'Lỗi không xác định từ Kira AI.' );
    }

    return $data['choices'][0]['message']['content'] ?? '';
}
```

---

### 4. Vision / Multimodal (phân tích hình ảnh)

Hỗ trợ cả chuẩn **OpenAI Multimodal** (URL công khai hoặc Base64 Data URI — khuyên dùng) và chuẩn **Gemini-native** (`parts` + `inlineData`).

```javascript
const response = await fetch('https://kiraai.vn/api/v1/chat/completions', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer YOUR_KIRA_API_KEY'
  },
  body: JSON.stringify({
    model: 'kira-3.5-flash',
    messages: [
      {
        role: 'user',
        content: [
          { type: 'text', text: 'Hãy mô tả chi tiết bức ảnh này.' },
          {
            type: 'image_url',
            image_url: {
              url: 'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQE...' // Hoặc URL công khai https://...
            }
          }
        ]
      }
    ]
  })
});
const data = await response.json();
console.log(data.choices[0].message.content);
```

---

### 5. Tạo và chỉnh sửa hình ảnh (`POST /api/v1/images/generations` & `/api/v1/images/edits`)

Cả 2 endpoint `/api/v1/images/generations` và `/api/v1/images/edits` đều hỗ trợ:
- **JSON**: truyền `prompt`, `model`, `aspect_ratio` (`"1:1"`, `"16:9"`, `"9:16"`, `"4:3"`, `"3:4"`) hoặc `size` chuẩn OpenAI (`"1024x1024"`, `"1536x1024"`, `"1024x1536"`, `"1024x768"`, `"768x1024"`).
- **Ảnh tham chiếu (Image-to-Image / Edit)**: truyền qua `reference_images` (hoặc `images` / `image` / `input_images`) dưới dạng `{ mime_type, data }`, Data URI `data:image/...;base64,...`, hoặc URL ảnh công khai.
- **`multipart/form-data`** (tối đa 50MB): dùng trực tiếp với `openai.images.edit(...)` của OpenAI SDK.
- **Kết quả trả về**: `data[0].b64_json` và `data[0].mime_type`.

```javascript
import fs from 'fs';
import OpenAI from 'openai';

// Cách 1: Dùng OpenAI SDK multipart tại /api/v1/images/edits
const openai = new OpenAI({
  baseURL: 'https://kiraai.vn/api/v1',
  apiKey: 'YOUR_KIRA_API_KEY'
});

const edited = await openai.images.edit({
  model: 'kira-3.0-image',
  image: fs.createReadStream('input.png'),
  prompt: 'Biến bức ảnh này thành tranh sơn dầu phong cách Phục Hưng',
  size: '1024x1024'
});

fs.writeFileSync('output_edited.png', Buffer.from(edited.data[0].b64_json, 'base64'));
```

---

### 6. Python client cho hình ảnh & video (hỗ trợ cả Veo/Kira Video lẫn Seedance 2.0 / 2.5)

> **Lưu ý quan trọng về phản hồi Video API:**
> - **Kira / Veo (`kira-3.0-video`, `kira-3.0-video-flash`)**: khi `done: true`, video nằm ở `status_data["data"][0]["b64_json"]`.
> - **Seedance / Yeta (`seedance-2.0-mini`, `seedance-2.0-fast`, `seedance-2.0-pro`, `seedance-2.5`)**: hỗ trợ thêm `resolution` (`480p`/`720p`/`1080p`/`4K`), `seconds` (`4–15s`, riêng `seedance-2.5` tới `30s`), `audio` (`True`/`False`), `first_frame`, `last_frame`, `reference_images`, `reference_videos` (tối đa 15s; **không** trộn `first_frame`/`last_frame` chung với `reference_images`/`reference_videos`). Khi `done: true`, phản hồi trả về `url` và `content_url` (`/v1/videos/:id/content`), tải binary MP4 qua `GET /api/v1/videos/:id/content`.

```python
import base64
import time
import requests


class KiraAIClient:
    def __init__(self, api_key, base_url="https://kiraai.vn"):
        self.api_key = api_key
        self.base_url = base_url.rstrip("/")
        self.headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        }

    def generate_image(self, prompt, aspect_ratio="16:9", model="kira-3.0-image", reference_images=None):
        """Tạo ảnh (Text-to-Image) hoặc biến đổi ảnh (Image-to-Image). Trả về (bytes, mime_type)."""
        payload = {"prompt": prompt, "model": model, "aspect_ratio": aspect_ratio}
        if reference_images:
            payload["reference_images"] = reference_images

        res = requests.post(
            f"{self.base_url}/api/v1/images/generations",
            json=payload,
            headers=self.headers,
            timeout=90,
        )
        res.raise_for_status()
        item = res.json()["data"][0]
        return base64.b64decode(item["b64_json"]), item.get("mime_type", "image/png")

    def generate_video_sync(
        self,
        prompt,
        model="kira-3.0-video",
        aspect_ratio="16:9",
        duration_seconds=6,
        resolution=None,
        audio=None,
        first_frame=None,
        last_frame=None,
        reference_images=None,
        reference_videos=None,
        poll_interval=10,
    ):
        """
        Tạo video đồng bộ (tự poll) cho cả Kira/Veo và Seedance 2.0 / 2.5.
        Trả về (video_bytes, metadata_dict).
        """
        payload = {
            "model": model,
            "prompt": prompt,
            "aspect_ratio": aspect_ratio,
            "duration_seconds": duration_seconds,
        }
        if resolution is not None:
            payload["resolution"] = resolution
        if audio is not None:
            payload["audio"] = audio
        if first_frame is not None:
            payload["first_frame"] = first_frame
        if last_frame is not None:
            payload["last_frame"] = last_frame
        if reference_images:
            payload["reference_images"] = reference_images
        if reference_videos:
            payload["reference_videos"] = reference_videos

        init_res = requests.post(
            f"{self.base_url}/api/v1/videos/generations",
            json=payload,
            headers=self.headers,
            timeout=60,
        )
        init_res.raise_for_status()
        op = init_res.json()

        # Trường hợp model hoàn tất ngay lập tức (sync response)
        if op.get("done") and op.get("data"):
            return base64.b64decode(op["data"][0]["b64_json"]), op

        op_id = op["id"]
        status_url = f"{self.base_url}/api/v1/videos/operations/{op_id}"

        while True:
            time.sleep(poll_interval)
            poll_res = requests.get(
                status_url,
                headers={"Authorization": f"Bearer {self.api_key}"},
                timeout=30,
            )
            poll_res.raise_for_status()
            status_data = poll_res.json()

            if status_data.get("status") == "failed":
                raise RuntimeError(f"Sinh video thất bại: {status_data.get('error')}")

            if status_data.get("status") == "completed" or status_data.get("done"):
                # 1. Kiểu Veo / Kira Video: trả base64 trong data[0].b64_json
                if status_data.get("data") and status_data["data"][0].get("b64_json"):
                    return base64.b64decode(status_data["data"][0]["b64_json"]), status_data

                # 2. Kiểu Seedance / Yeta: trả content_url hoặc url
                if status_data.get("content_url"):
                    dl_url = f"{self.base_url}{status_data['content_url']}"
                    dl_res = requests.get(
                        dl_url,
                        headers={"Authorization": f"Bearer {self.api_key}"},
                        timeout=120,
                    )
                    dl_res.raise_for_status()
                    return dl_res.content, status_data

                if status_data.get("url"):
                    dl_res = requests.get(status_data["url"], timeout=120)
                    dl_res.raise_for_status()
                    return dl_res.content, status_data

                raise RuntimeError("Video hoàn tất nhưng không có dữ liệu tải về.")
```

---

### 7. Text-to-Speech API (`POST /api/v1/audio/speech` & `GET /api/v1/audio/voices`)

Tương thích chuẩn OpenAI TTS.
- **Model**: `kira-3.0-flash-tts` (tối ưu tiếng Việt chuẩn phòng thu) hoặc `kira-2.0-flash-tts`.
- **Voice**: hỗ trợ 6 mã chuẩn OpenAI tự map sang giọng Kira:
  - `alloy` → `Kore` (Nữ miền Bắc, tự nhiên)
  - `echo` → `Fenrir` (Nam miền Bắc, trầm ấm)
  - `fable` → `Puck` (Nữ miền Nam, trẻ trung)
  - `onyx` → `Charon` (Nam miền Nam, mạnh mẽ)
  - `nova` → `Aoede` (Nữ miền Bắc, ấm áp đọc truyện)
  - `shimmer` → `Kore` (Nữ miền Bắc, trong trẻo hoạt ngôn)

```javascript
import fs from 'fs';
import OpenAI from 'openai';

const openai = new OpenAI({
  baseURL: 'https://kiraai.vn/api/v1',
  apiKey: 'YOUR_KIRA_API_KEY'
});

const mp3 = await openai.audio.speech.create({
  model: 'kira-3.0-flash-tts',
  voice: 'alloy',
  input: 'Chào mừng bạn đến với hệ sinh thái trí tuệ nhân tạo Kira AI.'
});

await fs.promises.writeFile('output.mp3', Buffer.from(await mp3.arrayBuffer()));
```

---

### 8. Web Search Tool API (`POST /api/v1/tools/search`)

Dùng cho AI agent hoặc ứng dụng cần tìm kiếm thông tin web thời gian thực (yêu cầu `Authorization: Bearer YOUR_KIRA_API_KEY`).

```javascript
const res = await fetch('https://kiraai.vn/api/v1/tools/search', {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer YOUR_KIRA_API_KEY'
  },
  body: JSON.stringify({
    query: 'Node.js 22 LTS release notes',
    count: 5
  })
});
const { results } = await res.json();
// results: [{ url, title, snippet, date }]
```

---

### 9. User Management & Quota API (`/api/v1/user/*`)

| Endpoint | Xác thực | Chức năng |
| :--- | :--- | :--- |
| `GET /api/v1/user/profile` | API Key / JWT | Lấy thông tin tài khoản, số dư `vnd_balance`, `token_balance`, `free_daily_limit`, `tokens_used_today`, `vnd_spent_today`. |
| `GET /api/v1/user/quota` | API Key / JWT | Xem `token_balance`, `free_tokens_used_today`, `free_daily_limit` (đồng bộ theo ngày Việt Nam) và danh sách `kira_models` / `free_models`. |
| `GET /api/v1/user/usage/summary` | API Key / JWT | Tổng số request, tổng token, chi tiêu VNĐ hôm nay & toàn thời gian, số tiền tiết kiệm từ gói. |
| `GET /api/v1/user/usage/logs` | API Key / JWT | Lịch sử gọi API có phân trang (`?page=1&limit=20&key_id=...&model=...`). |
| `GET /api/v1/user/usage/models` | API Key / JWT | Thống kê số request, token và chi phí theo từng model trong 7 ngày gần nhất. |
| `GET /api/v1/user/keys` | JWT Token | Liệt kê danh sách API key (đã ẩn ký tự giữa). |
| `POST /api/v1/user/keys` | JWT Token | Tạo API key mới (`{ "name": "My App" }`), trả `key_value` đầy đủ 1 lần duy nhất. |
| `PATCH /api/v1/user/keys/:id` | JWT Token | Đổi tên hoặc bật/tắt trạng thái (`{ "name": "...", "status": "active" \| "inactive" }`). |
| `DELETE /api/v1/user/keys/:id` | JWT Token | Xóa vĩnh viễn API key. |

---

### 10. API bổ trợ (`GET /api/v1/models` & `GET /api/v1/audio/voices`)

- **`GET /api/v1/models`** *(công khai hoặc kèm Bearer token)*: trả về `{ object: "list", data: [...] }` với các trường chính của từng model:
  - `id`, `name`, `type` (`chat` | `image` | `video` | `audio`), `group`, `status`, `is_free`, `is_partner`, `is_pro`, `is_featured`
  - `price_input_vnd`, `price_output_vnd`, `price_cache_read_vnd`, `price_cache_write_vnd`, `discount_percent`, `promo_end_at`, `active_time_window`
  - `input_types`, `input_limit`, `output_limit`, `input_limit_unit`, `output_limit_unit`, `video_config`
  - `has_token_package`, `usage_count`, `uptime`
- **`GET /api/v1/audio/voices`** *(công khai)*: trả về danh sách 6 giọng đọc (`alloy`, `echo`, `fable`, `onyx`, `nova`, `shimmer`) kèm `mapped_to`, `gender`, `description`, `language`.

---

## 🔒 Bảo mật & quy tắc vàng

1. **Không để lộ API Key ở client-side**: không gọi trực tiếp Kira AI từ trình duyệt bằng API Key cố định; luôn đi qua backend proxy của ứng dụng.
2. **Dùng streaming cho câu trả lời dài**: bật `stream: true` cùng `stream_options: { include_usage: true }` để cải thiện trải nghiệm người dùng và tránh timeout kết nối.
3. **Xử lý media thông minh**: ảnh trả về `b64_json` nên decode thành file vật lý (hoặc đẩy lên R2/S3/WordPress Media) thay vì lưu nguyên chuỗi base64 vào database. Với video Seedance, tải qua `content_url` kèm header `Authorization`.
4. **Đặt timeout hợp lý**: đặt timeout tối thiểu **60–90 giây** cho tác vụ sinh nội dung dài, tạo ảnh hoặc khởi tạo video, và poll video cách nhau **5–10 giây**.
