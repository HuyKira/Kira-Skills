---
name: kiraai-remotion-video
description: Build premium promotional videos using Remotion, incorporating AI-generated voiceovers from Kira AI's TTS service.
---

# Quy trình dựng video với Remotion và Kira AI TTS

Tài liệu này cung cấp hướng dẫn từng bước để thiết kế, tạo giọng nói AI và kết xuất các video quảng cáo chất lượng cao bằng công nghệ Remotion (React) kết hợp với API chuyển đổi văn bản thành giọng nói (TTS) của Kira AI.

---

## 1. Tạo giọng nói thuyết minh (Voiceover generation)

Sử dụng API TTS của Kira AI để tạo tệp âm thanh WAV từ kịch bản văn bản của từng phân cảnh.

### Cấu hình API Kira AI TTS
* **Endpoint**: `https://kiraai.vn/api/v1/audio/speech`
* **Model**: `kira-3.0-flash-tts`
* **Headers**: `Authorization: Bearer <KIRA_API_KEY>`
* **Voice**: `Orus` (Giọng nam chuẩn tiếng Việt, ấm áp và rõ chữ)
* **Speed**: Thường cấu hình TTS ở mức `1.15` để giọng đọc nhanh và tràn đầy năng lượng.

### Kịch bản Script mẫu (`generate-voiceover.mjs`)
Tạo file script Node.js trong thư mục `scripts/` của dự án để tự động tải và chuyển đổi âm thanh PCM thô thành WAV:

```javascript
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.join(__dirname, '..', 'public', 'voiceover');

const API_BASE = 'https://kiraai.vn/api/v1';
const API_KEY = process.env.KIRA_API_KEY || 'YOUR_API_KEY_HERE';

const scenes = [
  { filename: 'scene1.wav', text: 'Nội dung thuyết minh phân cảnh 1...', voice: 'Orus' },
  { filename: 'scene2.wav', text: 'Nội dung thuyết minh phân cảnh 2...', voice: 'Orus' }
];

// Hàm đóng gói định dạng PCM thô sang file WAV chuẩn
function pcmToWav(pcmBuffer, sampleRate = 24000, numChannels = 1, bitsPerSample = 16) {
  const byteRate = sampleRate * numChannels * (bitsPerSample / 8);
  const blockAlign = numChannels * (bitsPerSample / 8);
  const dataSize = pcmBuffer.length;
  const headerSize = 44;
  const wav = Buffer.alloc(headerSize + dataSize);

  wav.write('RIFF', 0);
  wav.writeUInt32LE(36 + dataSize, 4);
  wav.write('WAVE', 8);
  wav.write('fmt ', 12);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(numChannels, 22);
  wav.writeUInt32LE(sampleRate, 24);
  wav.writeUInt32LE(byteRate, 28);
  wav.writeUInt16LE(blockAlign, 32);
  wav.writeUInt16LE(bitsPerSample, 34);
  wav.write('data', 36);
  wav.writeUInt32LE(dataSize, 40);
  pcmBuffer.copy(wav, headerSize);

  return wav;
}

function stripLeadingZeros(buffer) {
  let offset = 0;
  while (offset < buffer.length - 1 && buffer[offset] === 0 && buffer[offset + 1] === 0) {
    offset += 2;
  }
  return buffer.subarray(offset);
}

async function generate() {
  if (!fs.existsSync(PUBLIC_DIR)) fs.mkdirSync(PUBLIC_DIR, { recursive: true });
  for (const scene of scenes) {
    const response = await fetch(`${API_BASE}/audio/speech`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${API_KEY}`,
      },
      body: JSON.stringify({
        model: 'kira-3.0-flash-tts',
        input: scene.text,
        voice: scene.voice,
        speed: 1.15
      }),
    });
    const rawBuffer = Buffer.from(await response.arrayBuffer());
    const pcmData = stripLeadingZeros(rawBuffer);
    const wavData = pcmToWav(pcmData);
    fs.writeFileSync(path.join(PUBLIC_DIR, scene.filename), wavData);
  }
}
generate();
```

---

## 2. Tính toán và Cấu hình thời gian (Timing & Composition)

Để video chạy tự nhiên và người xem kịp tiếp nhận thông tin, **mỗi phân cảnh phải đợi 2 giây (60 frames ở tốc độ 30fps) sau khi âm thanh kết thúc** mới chuyển qua phân cảnh tiếp theo.

### Công thức tính số Frames của mỗi Phân cảnh:
$$\text{Số Frames} = \left( \frac{\text{Thời lượng File âm thanh (giây)}}{\text{Tỷ lệ Playback Rate}} \times 30\text{ fps} \right) + 60\text{ frames}$$

*Ví dụ: File âm thanh dài 6.67 giây, chạy với tốc độ `1.15x`:*
*   Thời lượng thực tế: $6.67 / 1.15 = 5.8 \text{ giây}$
*   Số frames âm thanh chạy: $5.8 \times 30 = 174 \text{ frames}$
*   Thời lượng phân cảnh: $174 + 60\text{ (chờ 2s)} = 234\text{ frames}$.

### Cấu hình file `KiraImagePromo.tsx`
Khai báo các Sequence tương ứng với cấu hình thời gian tính toán được:

```tsx
const SCENE_CONFIG = {
  intro: { from: 0, duration: 234 },
  features: { from: 234, duration: 323 },
  steps: { from: 557, duration: 284 },
  outro: { from: 841, duration: 225 },
};
```

---

## 3. Thiết kế giao diện và Chuyển động (Aesthetics & Animation)

Để video đạt hiệu ứng cao nhất, áp dụng các tiêu chuẩn thiết kế cao cấp:

### A. Phân tầng hiển thị (Layering & Z-Index)
Khi có hình ảnh di chuyển hoặc cuộn Parallax từ dưới chân màn hình đi lên, **luôn giữ phần văn bản nổi trên đầu**:
*   Thẻ tiêu đề hoặc thẻ nội dung: Thiết lập `zIndex: 10` và nền đặc để không bị lộ hình ảnh chạy bên dưới.
*   Thư viện ảnh cuộn hoặc hình ảnh nền: Thiết lập `zIndex: 1` và để các cột ảnh trượt xuống dưới thẻ chữ một cách tự nhiên.

### B. Slide ảnh trình diễn dạng Ken Burns (Intro)
Thay vì hiển thị ảnh tĩnh, sử dụng slideshow 4 hình lần lượt chuyển động:
*   **Aspect Ratio**: Nên chọn tỷ lệ 3:4 hoặc 9:16 tùy theo thiết kế.
*   **Ken Burns effect**: Scale từ `1.12` về `1.0` để tạo chiều sâu tịnh tiến.
*   **Cross-fade**: Overlap khoảng 4-8 frames giữa các ảnh và dùng hàm `interpolate` của Remotion để làm mờ chồng mượt mà khi chuyển đổi slide.

### C. Screenshot Công cụ Full Bleed (Cận cảnh)
*   Để ảnh mô phỏng công cụ thực tế không bị thụt lề, hãy đặt nó trong container absolute ở chân màn hình:
    ```tsx
    position: "absolute",
    bottom: 65, // Để chừa khoảng trống chân video thoáng đãng
    left: 0,
    right: 0,
    width: "100%",
    ```

---

## 4. Biên dịch và Xuất bản video (Rendering)

Sử dụng lệnh Remotion CLI để tiến hành kết xuất sản phẩm chất lượng cao:

```bash
# Cú pháp kết xuất video
npx remotion render <CompositionId> out/<OutputName>.mp4

# Ví dụ thực tế
npx remotion render KiraImagePromo out/kira-image-promo.mp4
```

---

## 5. Quy tắc viết nội dung Tiếng Việt (BẮT BUỘC)

*   **Viết hoa**: Tiêu đề và thẻ Heading (H2, H3, H4) **chỉ viết hoa chữ cái đầu tiên của câu/dòng** và danh từ riêng. Tuyệt đối không dùng kiểu viết hoa mọi chữ cái đầu của từ (Title Case).
*   **Hiển thị tên miền**: Luôn viết hoa các chữ cái đại diện cho thương hiệu (Ví dụ: `KiraAI.vn`).
