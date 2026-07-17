# Hướng dẫn cài 9Router trên điện thoại bằng Termux

File script chính: `9router-phone.sh`

Mục tiêu: người dùng chỉ cần tải file `9router-phone.sh` về điện thoại, mở Termux, chạy vài lệnh copy từ thư mục Download, sau đó script tự cài 9Router bản mới nhất từ GitHub.

---

## 1. Cần chuẩn bị trước

### 1.1. Điện thoại Android

- Nên cắm sạc trong lúc cài.
- Nên dùng Wi-Fi ổn định.
- Không tắt Termux khi script đang chạy.
- Quá trình build có thể mất 5-30 phút tùy điện thoại.

### 1.2. Cài Termux đúng nguồn

Khuyến nghị cài Termux từ F-Droid, không dùng bản cũ trên Google Play.

1. Mở trình duyệt trên điện thoại.
2. Vào: <https://f-droid.org>
3. Tải và cài F-Droid.
4. Mở F-Droid.
5. Tìm `Termux`.
6. Cài `Termux`.
7. Nếu muốn tự chạy lại sau khi khởi động điện thoại, cài thêm:
   - `Termux:API`
   - `Termux:Boot`

### 1.3. Chuẩn bị Cloudflare và tên miền

Bạn cần có một tên miền đã thêm vào Cloudflare.

Ví dụ tên miền:

```text
website.com
bot.website.com
```

Không nhập dạng:

```text
https://website.com
http://website.com
website.com/path
```

Các bước chuẩn bị Cloudflare:

1. Vào <https://dash.cloudflare.com>
2. Đăng nhập Cloudflare.
3. Chọn `Add a site`.
4. Nhập tên miền của bạn.
5. Chọn gói `Free`.
6. Cloudflare sẽ cấp 2 Nameserver.
7. Vào nơi bạn mua tên miền.
8. Đổi Nameserver của tên miền sang 2 Nameserver Cloudflare cấp.
9. Chờ Cloudflare báo domain `Active`.

---

## 2. Tải file script về điện thoại

Bạn có thể tải file `9router-phone.sh` bằng trình duyệt điện thoại.

Sau khi tải xong, file thường nằm ở thư mục:

```text
Download
```

Trong Termux, thư mục Download thường được truy cập qua:

```text
~/storage/downloads
```

Nhưng để dùng được đường dẫn này, cần cấp quyền bộ nhớ cho Termux.

---

## 3. Mở Termux và cấp quyền bộ nhớ

Mở app Termux, chạy lệnh:

```bash
termux-setup-storage
```

Nếu Android hiện hộp thoại xin quyền:

1. Bấm `Allow` / `Cho phép`.
2. Quay lại Termux.
3. Chờ lệnh chạy xong.

Kiểm tra thư mục Download:

```bash
ls ~/storage/downloads
```

Nếu thấy file `9router-phone.sh` trong danh sách là đúng.

---

## 4. Copy script từ Download về Home của Termux

Chạy lệnh:

```bash
cp ~/storage/downloads/9router-phone.sh ~/
```

Kiểm tra file đã được copy:

```bash
ls ~/
```

Bạn cần thấy:

```text
9router-phone.sh
```

---

## 5. Cấp quyền chạy cho script

Chạy:

```bash
chmod +x ~/9router-phone.sh
```

---

## 6. Chạy script cài đặt

Chạy:

```bash
bash ~/9router-phone.sh
```

Hoặc:

```bash
~/9router-phone.sh
```

---

## 7. Những thông tin script sẽ hỏi bạn

Script sẽ hướng dẫn ngay trên màn hình Termux. Dưới đây là ý nghĩa từng phần.

### 7.1. Xác nhận đã sẵn sàng

Script hỏi:

```text
Bạn đã cài Termux từ F-Droid và đang sẵn sàng cài 9Router? [Y/n]:
```

Nếu đã sẵn sàng, bấm:

```text
Enter
```

hoặc nhập:

```text
Y
```

### 7.2. Nhập tên miền

Script hỏi:

```text
Nhập tên miền của bạn:
```

Nhập tên miền không có `https://`.

Ví dụ đúng:

```text
website.com
```

hoặc:

```text
bot.website.com
```

Ví dụ sai:

```text
https://website.com
website.com/
website.com/path
```

### 7.3. Nhập mật khẩu ban đầu

Script hỏi:

```text
Nhập mật khẩu ban đầu (Enter = admin):
```

Bạn có thể:

- Bấm `Enter` để dùng mật khẩu mặc định là `admin`.
- Hoặc nhập mật khẩu riêng.

Khuyến nghị nếu chạy public qua domain thật: nên đặt mật khẩu mạnh.

Ví dụ:

```text
MyStrongPassword123
```

### 7.4. JWT Secret

Script sẽ tự sinh JWT Secret an toàn và hỏi:

```text
Chọn [1] dùng secret tự sinh, [2] tự nhập (Enter = 1):
```

Khuyến nghị:

```text
Enter
```

hoặc:

```text
1
```

Chỉ chọn `2` nếu bạn biết rõ mình cần dùng secret riêng.

### 7.5. Port nội bộ

Script hỏi:

```text
Nhập port nội bộ (Enter = 30128):
```

Khuyến nghị bấm:

```text
Enter
```

để dùng port mặc định `30128`.

Chỉ đổi port nếu bạn biết port đó đang bị app khác chiếm.

### 7.6. Xác nhận thông tin

Script sẽ hiển thị lại thông tin:

- Domain
- Mật khẩu ban đầu
- Port
- Tunnel name
- GitHub repo
- Branch

Nếu đúng, nhập:

```text
y
```

rồi bấm `Enter`.

---

## 8. Bước Cloudflare Tunnel Login

Đây là phần thủ công quan trọng nhất.

Khi script chạy tới Cloudflare, Termux sẽ hiện một link dạng:

```text
https://dash.cloudflare.com/...
```

Bạn làm như sau:

1. Copy link đó.
2. Mở Chrome hoặc trình duyệt trên điện thoại.
3. Dán link vào thanh địa chỉ.
4. Đăng nhập Cloudflare nếu được yêu cầu.
5. Chọn đúng domain bạn đã nhập trong script.
6. Bấm `Authorize`.
7. Quay lại Termux.
8. Chờ script tiếp tục.

Không tắt Termux trong lúc này.

---

## 9. Sau khi cài xong

Nếu thành công, script sẽ hiện thông tin tương tự:

```text
✅ 9Router đã được cài đặt và khởi chạy.

Website: https://website.com
Mật khẩu ban đầu: admin
Port nội bộ: 30128
```

Mở trình duyệt và truy cập domain của bạn:

```text
https://website.com
```

Nếu chưa vào được ngay, chờ 1-5 phút để DNS Cloudflare cập nhật.

---

## 10. Lệnh quản lý sau khi cài

### 10.1. Khởi động lại app và tunnel

```bash
bash ~/9router/start-all.sh
```

### 10.2. Xem log 9Router

```bash
tmux attach -t 9router
```

Thoát màn hình log tmux:

```text
Ctrl + B
```

sau đó bấm:

```text
D
```

### 10.3. Xem log Cloudflare Tunnel

```bash
tmux attach -t tunnel
```

Thoát màn hình log tmux:

```text
Ctrl + B
```

sau đó bấm:

```text
D
```

### 10.4. Dừng app

```bash
tmux kill-session -t 9router
```

### 10.5. Dừng tunnel

```bash
tmux kill-session -t tunnel
```

### 10.6. Update 9Router về bản mới

Sau khi cài xong, script update nằm trong thư mục `~/9router`.

Chạy:

```bash
bash ~/9router/9router-update.sh --force
```

---

## 11. File thông tin sau khi cài

Script sẽ lưu thông tin cài đặt tại:

```bash
~/.9router/install-info.txt
```

Xem bằng lệnh:

```bash
cat ~/.9router/install-info.txt
```

Log cài đặt nằm tại:

```bash
~/.9router/9router-phone.log
```

Xem log:

```bash
cat ~/.9router/9router-phone.log
```

---

## 12. Lỗi thường gặp

### 12.1. Không thấy file trong Download

Kiểm tra lại tên file:

```bash
ls ~/storage/downloads
```

Nếu file bị đổi tên thành `9router-phone.sh.txt`, hãy đổi lại trên app quản lý file hoặc dùng lệnh:

```bash
mv ~/storage/downloads/9router-phone.sh.txt ~/storage/downloads/9router-phone.sh
```

Sau đó copy lại:

```bash
cp ~/storage/downloads/9router-phone.sh ~/
```

### 12.2. `termux-setup-storage` không hoạt động

Hãy vào Android Settings:

```text
Settings → Apps → Termux → Permissions → Files and media → Allow
```

Sau đó mở lại Termux và chạy:

```bash
termux-setup-storage
```

### 12.3. Lỗi `Permission denied`

Chạy lại:

```bash
chmod +x ~/9router-phone.sh
bash ~/9router-phone.sh
```

### 12.4. Domain báo 502 Bad Gateway

Kiểm tra app có chạy không:

```bash
tmux attach -t 9router
```

Kiểm tra tunnel:

```bash
tmux attach -t tunnel
```

Khởi động lại:

```bash
bash ~/9router/start-all.sh
```

### 12.5. Cloudflare login thất bại

Chạy lại script hoặc chạy thủ công:

```bash
cloudflared tunnel login
```

Sau đó chạy lại:

```bash
bash ~/9router-phone.sh
```

### 12.6. Build bị dừng hoặc điện thoại báo hết RAM

Cách xử lý:

1. Đóng các app khác.
2. Cắm sạc.
3. Đảm bảo còn trống bộ nhớ.
4. Chạy lại:

```bash
bash ~/9router-phone.sh
```

---

## 13. Cách chạy nhanh nếu tải trực tiếp từ GitHub

Nếu không tải file bằng trình duyệt mà muốn chạy thẳng từ GitHub:

```bash
curl -sL https://raw.githubusercontent.com/decolua/9router/master/9router-phone.sh | bash
```

Cách này cần mạng ổn định và file `9router-phone.sh` đã được đưa lên đúng repository GitHub.

---

## 14. Tóm tắt lệnh cho người dùng tải file về Download

Nếu bạn đã tải `9router-phone.sh` vào thư mục Download, mở Termux và chạy lần lượt:

```bash
termux-setup-storage
cp ~/storage/downloads/9router-phone.sh ~/
chmod +x ~/9router-phone.sh
bash ~/9router-phone.sh
```
