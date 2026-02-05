# Hyperliquid Node Setup Guide (WSL Ubuntu)

Hướng dẫn chi tiết từng bước chạy Hyperliquid non-validator node trên Windows WSL Ubuntu.

---

## PHẦN 1: MỞ WSL UBUNTU

### Bước 1.1: Mở PowerShell

Nhấn `Windows + X` → chọn **Windows Terminal** hoặc **PowerShell**

### Bước 1.2: Vào WSL Ubuntu

```powershell
wsl -d Ubuntu
```

Nếu chưa cài Ubuntu, chạy:
```powershell
wsl --install -d Ubuntu
```

---

## PHẦN 2: KIỂM TRA CẤU HÌNH HỆ THỐNG

### Bước 2.1: Kiểm tra RAM

```bash
free -h
```

**Yêu cầu:** Tối thiểu 4GB, khuyến nghị 8GB+

**Kết quả mẫu:**
```
              total        used        free
Mem:          7.7Gi       1.2Gi       6.0Gi
```

### Bước 2.2: Kiểm tra dung lượng disk

```bash
df -h /
```

**Yêu cầu:** Tối thiểu 200GB free

**Kết quả mẫu:**
```
Filesystem      Size  Used Avail Use% Mounted on
/dev/sdc        251G   15G  224G   7% /
```

### Bước 2.3: Kiểm tra kết nối mạng

```bash
ping -c 3 google.com
```

**Kết quả OK:** Thấy `3 packets transmitted, 3 received`

---

## PHẦN 3: CẬP NHẬT HỆ THỐNG

### Bước 3.1: Update package list

```bash
sudo apt update
```

Nhập password khi được hỏi.

### Bước 3.2: Upgrade packages

```bash
sudo apt upgrade -y
```

Đợi vài phút cho chạy xong.

---

## PHẦN 4: CÀI DOCKER

### Bước 4.1: Cài các package cần thiết

```bash
sudo apt install -y ca-certificates curl gnupg lsb-release
```

### Bước 4.2: Thêm Docker GPG key

```bash
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
```

### Bước 4.3: Thêm Docker repository

```bash
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
```

### Bước 4.4: Cài Docker

```bash
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
```

### Bước 4.5: Thêm user vào group docker

```bash
sudo usermod -aG docker $USER
```

### Bước 4.6: Khởi động Docker service

```bash
sudo service docker start
```

### Bước 4.7: QUAN TRỌNG - Đóng và mở lại terminal

```bash
exit
```

Rồi mở lại WSL:
```powershell
wsl -d Ubuntu
```

### Bước 4.8: Kiểm tra Docker đã cài thành công

```bash
docker --version
```

**Kết quả OK:** `Docker version 24.x.x` hoặc cao hơn

```bash
docker ps
```

**Kết quả OK:** Hiện bảng trống (không có lỗi permission)

---

## PHẦN 5: TẠO THƯ MỤC VÀ CẤU HÌNH

### Bước 5.1: Tạo thư mục data

```bash
mkdir -p ~/hl-data
```

### Bước 5.2: Lấy gossip config từ Hyperliquid

```bash
curl -s -X POST \
  --header "Content-Type: application/json" \
  --data '{ "type": "gossipRootIps" }' \
  https://api.hyperliquid.xyz/info > ~/hl-data/override_gossip_config.json
```

### Bước 5.3: Kiểm tra file config

```bash
cat ~/hl-data/override_gossip_config.json
```

**Kết quả OK:** Thấy danh sách IP dạng `["1.2.3.4", "5.6.7.8", ...]`

---

## PHẦN 6: TẠO DOCKER IMAGE

### Bước 6.1: Tạo thư mục build

```bash
mkdir -p ~/hl-docker-build
cd ~/hl-docker-build
```

### Bước 6.2: Tạo Dockerfile

Copy và paste TOÀN BỘ block sau (từ `cat` đến `EOF`):

```bash
cat <<'EOF' > Dockerfile
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y curl ca-certificates jq gnupg && rm -rf /var/lib/apt/lists/*
WORKDIR /root

# Download Visor
RUN curl -sL "https://binaries.hyperliquid.xyz/Mainnet/hl-visor" -o hl-visor && chmod a+x hl-visor

# Configure Chain
RUN echo '{"chain": "Mainnet"}' > visor.json

# Download and Import GPG Key
RUN curl -sL https://raw.githubusercontent.com/hyperliquid-dex/node/main/pub_key.asc -o pub_key.asc && \
    gpg --import pub_key.asc

# Entrypoint
CMD ["./hl-visor", "run-non-validator"]
EOF
```

### Bước 6.3: Kiểm tra Dockerfile đã tạo

```bash
cat Dockerfile
```

**Kết quả OK:** Thấy nội dung Dockerfile vừa tạo

### Bước 6.4: Build Docker image

```bash
docker build -t hyperliquid-node .
```

**Đợi 2-5 phút** cho build xong. Kết quả cuối cùng phải có dòng:
```
Successfully tagged hyperliquid-node:latest
```

---

## PHẦN 7: CHẠY NODE

### Bước 7.1: Xóa container cũ (nếu có)

```bash
docker rm -f hyperliquid 2>/dev/null || true
```

### Bước 7.2: Chạy node

```bash
docker run -d \
  --name hyperliquid \
  --restart always \
  --network host \
  -v ~/hl-data/override_gossip_config.json:/root/override_gossip_config.json \
  -v ~/hl-data/hl:/root/hl \
  hyperliquid-node
```

### Bước 7.3: Kiểm tra container đang chạy

```bash
docker ps
```

**Kết quả OK:** Thấy container `hyperliquid` với status `Up`

---

## PHẦN 8: KIỂM TRA NODE HOẠT ĐỘNG

### Bước 8.1: Xem logs

```bash
docker logs -f hyperliquid
```

### Bước 8.2: Hiểu logs

**Giai đoạn 1 - Đang download state (5-15 phút):**
```
reading bytes for abci_stream recv greeting: 100000000/743000000
reading bytes for abci_stream recv greeting: 200000000/743000000
...
```
→ Con số đầu tăng dần đến con số sau = đang tải OK

**Giai đoạn 2 - Đã sync xong, đang chạy:**
```
applied block 883420000
applied block 883420100
...
```
→ Node đang hoạt động bình thường!

**Nhấn `Ctrl+C` để thoát xem logs.**

---

## PHẦN 9: CÁC LỆNH THƯỜNG DÙNG

### Xem logs (20 dòng cuối)
```bash
docker logs hyperliquid --tail 20
```

### Xem logs realtime
```bash
docker logs -f hyperliquid
```

### Dừng node
```bash
docker stop hyperliquid
```

### Khởi động node
```bash
docker start hyperliquid
```

### Restart node
```bash
docker restart hyperliquid
```

### Xem trạng thái
```bash
docker ps
```

### Xem dung lượng data
```bash
du -sh ~/hl-data/
```

---

## PHẦN 10: KHẮC PHỤC SỰ CỐ

### Lỗi 1: "early eof" liên tục

**Nguyên nhân:** Mạng không ổn định

**Cách khắc phục:**
```bash
docker restart hyperliquid
```

Nếu vẫn lỗi → kiểm tra lại mạng internet.

### Lỗi 2: "missing file: visor_abci_state.json"

**Nguyên nhân:** Bình thường khi node đang sync lần đầu

**Cách khắc phục:** Đợi cho node download xong state (xem logs có `reading bytes` tăng dần không)

### Lỗi 3: Node không sync được sau nhiều giờ

**Cách khắc phục:** Xóa data và chạy lại từ đầu:
```bash
docker rm -f hyperliquid
rm -rf ~/hl-data/hl
```
Rồi quay lại **Bước 7.2** chạy lại.

### Lỗi 4: Docker không chạy

```bash
sudo service docker start
```

### Lỗi 5: Permission denied khi chạy docker

```bash
sudo usermod -aG docker $USER
exit
```
Rồi mở lại WSL.

### Lỗi 6: Hết dung lượng disk

```bash
# Kiểm tra disk
df -h

# Xóa docker cache
docker system prune -a
```

---

## PHẦN 11: CẤU HÌNH WSL (TÙY CHỌN)

Nếu node chạy chậm hoặc bị kill, tăng RAM cho WSL:

### Bước 11.1: Tạo file config WSL

Mở Notepad, paste nội dung sau:
```ini
[wsl2]
memory=8GB
swap=4GB
```

### Bước 11.2: Lưu file

Lưu thành file: `C:\Users\<tên-user-windows>\.wslconfig`

(Thay `<tên-user-windows>` bằng tên user thật)

### Bước 11.3: Restart WSL

Mở PowerShell, chạy:
```powershell
wsl --shutdown
```

Rồi mở lại WSL.

---

## HOÀN THÀNH!

Nếu thấy logs hiện `applied block XXXXXX` liên tục → Node đang chạy thành công!

**Gửi screenshot logs nếu cần hỗ trợ.**
