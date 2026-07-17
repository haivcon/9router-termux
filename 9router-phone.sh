#!/data/data/com.termux/files/usr/bin/bash
#
# 9Router Fresh Install for Android Termux
# One-shot installer: installs Termux dependencies, clones latest 9Router from GitHub,
# builds/deploys it on the phone, configures Cloudflare Tunnel, and starts services.
#
# Recommended usage in Termux:
#   curl -sL https://raw.githubusercontent.com/decolua/9router/master/9router-phone.sh | bash
#
# Local usage when the file is in Android Download:
#   cp ~/storage/downloads/9router-phone.sh ~/
#   bash ~/9router-phone.sh
#
# Notes:
# - This script is designed for Termux on Android.
# - It intentionally asks only for values that cannot be safely automated:
#   domain, initial password, optional JWT secret, optional port, Cloudflare authorization.
#

set -euo pipefail

# ==============================================================================
# Defaults
# ==============================================================================

REPO_URL="${NINEROUTER_REPO_URL:-https://github.com/decolua/9router.git}"
BRANCH="${NINEROUTER_BRANCH:-master}"

APP_DIR="${NINEROUTER_APP_DIR:-$HOME/9router}"
SRC_DIR="${NINEROUTER_SRC_DIR:-$HOME/9router-src}"
DEPLOY_TMP="$HOME/9router-deploy-tmp"
STATE_DIR="$HOME/.9router"
BACKUP_ROOT="$HOME/9router-backups"
INSTALL_INFO="$STATE_DIR/install-info.txt"
LOG_FILE="$STATE_DIR/9router-phone.log"

DEFAULT_TUNNEL_NAME="${NINEROUTER_TUNNEL_NAME:-9router-phone}"
DEFAULT_PORT="${NINEROUTER_PORT:-30128}"
DEFAULT_PASSWORD="${NINEROUTER_INITIAL_PASSWORD:-admin}"

DOMAIN=""
DOMAIN_URL=""
INITIAL_PASSWORD=""
JWT_SECRET=""
PORT=""
TUNNEL_NAME="$DEFAULT_TUNNEL_NAME"
TUNNEL_ID=""

# ==============================================================================
# UI helpers
# ==============================================================================

if [ -t 1 ]; then
  C_RESET="$(printf '\033[0m')"
  C_BOLD="$(printf '\033[1m')"
  C_DIM="$(printf '\033[2m')"
  C_RED="$(printf '\033[31m')"
  C_GREEN="$(printf '\033[32m')"
  C_YELLOW="$(printf '\033[33m')"
  C_BLUE="$(printf '\033[34m')"
  C_MAGENTA="$(printf '\033[35m')"
  C_CYAN="$(printf '\033[36m')"
else
  C_RESET=""
  C_BOLD=""
  C_DIM=""
  C_RED=""
  C_GREEN=""
  C_YELLOW=""
  C_BLUE=""
  C_MAGENTA=""
  C_CYAN=""
fi

mkdir -p "$STATE_DIR" "$BACKUP_ROOT"

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE"
}

say() {
  printf '%b\n' "$*"
  log "$(printf '%s' "$*" | sed 's/\x1b\[[0-9;]*m//g')"
}

line() {
  say "${C_DIM}────────────────────────────────────────────────────────────${C_RESET}"
}

section() {
  say ""
  say "${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗${C_RESET}"
  printf '%b\n' "${C_CYAN}${C_BOLD}║${C_RESET}  $1"
  say "${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}"
  log "SECTION: $1"
}

success() {
  say "${C_GREEN}✅ $*${C_RESET}"
}

warn() {
  say "${C_YELLOW}⚠️  $*${C_RESET}"
}

error() {
  say "${C_RED}❌ $*${C_RESET}"
}

info() {
  say "${C_BLUE}ℹ️  $*${C_RESET}"
}

die() {
  error "$*"
  say ""
  say "${C_YELLOW}Bạn có thể xem log chi tiết tại:${C_RESET} $LOG_FILE"
  exit 1
}

pause_enter() {
  printf '%b' "${C_BOLD}Bấm Enter để tiếp tục...${C_RESET} "
  read -r _ || true
}

ask_yes_no() {
  local prompt="$1"
  local default="${2:-N}"
  local answer=""

  if [ "$default" = "Y" ]; then
    printf '%b' "${C_BOLD}${prompt} [Y/n]: ${C_RESET}"
  else
    printf '%b' "${C_BOLD}${prompt} [y/N]: ${C_RESET}"
  fi

  read -r answer || true
  answer="${answer:-$default}"

  case "$answer" in
    y|Y|yes|YES|Yes) return 0 ;;
    *) return 1 ;;
  esac
}

need_termux() {
  if [ ! -d "/data/data/com.termux/files/usr" ]; then
    die "Script này chỉ dành cho Termux trên Android. Hãy mở bằng app Termux rồi chạy lại."
  fi
}

banner() {
  clear 2>/dev/null || true
  say "${C_MAGENTA}${C_BOLD}"
  say "   ___  ____             __           "
  say "  / _ \/ __ \____  __  _/ /____  _____"
  say " / // / /_/ / __ \/ / / / __/ _ \/ ___/"
  say "/__  / _, _/ /_/ / /_/ / /_/  __/ /    "
  say "  /_/_/ |_|\____/\__,_/\__/\___/_/     "
  say "${C_RESET}"
  say "${C_BOLD}9Router Fresh Install - Cài mới từ GitHub trên Android Termux${C_RESET}"
  line
  say "Script này sẽ tự động:"
  say "  1. Cài môi trường Termux cần thiết"
  say "  2. Clone mã nguồn 9Router mới nhất từ GitHub"
  say "  3. Build Next.js standalone trực tiếp trên điện thoại"
  say "  4. Cấu hình domain, Cloudflare Tunnel và DNS"
  say "  5. Khởi chạy 9Router trong tmux"
  line
  warn "Quá trình build có thể mất 5-20 phút, tùy cấu hình điện thoại."
  warn "Hãy cắm sạc, giữ mạng ổn định và không tắt Termux khi đang chạy."
  say ""
}

# ==============================================================================
# Input guidance
# ==============================================================================

print_domain_guide() {
  cat <<EOF

${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗
║  📌 BƯỚC 1: NHẬP TÊN MIỀN CỦA BẠN                         ║
╠══════════════════════════════════════════════════════════════╣${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  Tên miền là địa chỉ web để bạn truy cập 9Router từ
${C_CYAN}${C_BOLD}║${C_RESET}  Internet, ví dụ: website.com hoặc bot.website.com
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_YELLOW}${C_BOLD}TRƯỚC KHI NHẬP, bạn nên chuẩn bị:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  1. Đã mua / sở hữu một tên miền.
${C_CYAN}${C_BOLD}║${C_RESET}  2. Đã thêm tên miền vào Cloudflare:
${C_CYAN}${C_BOLD}║${C_RESET}     - Vào https://dash.cloudflare.com
${C_CYAN}${C_BOLD}║${C_RESET}     - Add a site
${C_CYAN}${C_BOLD}║${C_RESET}     - Nhập tên miền
${C_CYAN}${C_BOLD}║${C_RESET}     - Chọn gói Free
${C_CYAN}${C_BOLD}║${C_RESET}  3. Đã đổi Nameserver ở nơi mua tên miền sang
${C_CYAN}${C_BOLD}║${C_RESET}     Nameserver mà Cloudflare cấp.
${C_CYAN}${C_BOLD}║${C_RESET}  4. Cloudflare nên báo trạng thái Active.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_GREEN}Cách nhập đúng:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}     website.com
${C_CYAN}${C_BOLD}║${C_RESET}     bot.website.com
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_RED}Không nhập:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}     https://website.com/
${C_CYAN}${C_BOLD}║${C_RESET}     http://website.com
${C_CYAN}${C_BOLD}║${C_RESET}     website.com/path
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}

EOF
}

print_password_guide() {
  cat <<EOF

${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗
║  🔐 BƯỚC 2: ĐẶT MẬT KHẨU ĐĂNG NHẬP 9ROUTER                ║
╠══════════════════════════════════════════════════════════════╣${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  Đây là mật khẩu ban đầu để đăng nhập vào web 9Router.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_YELLOW}${C_BOLD}Lưu ý quan trọng:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  - Mật khẩu mặc định nếu bỏ trống là: admin
${C_CYAN}${C_BOLD}║${C_RESET}  - Hãy ghi nhớ mật khẩu này.
${C_CYAN}${C_BOLD}║${C_RESET}  - Sau lần đăng nhập đầu tiên, 9Router có thể yêu cầu
${C_CYAN}${C_BOLD}║${C_RESET}    bạn đổi mật khẩu.
${C_CYAN}${C_BOLD}║${C_RESET}  - Nếu quên mật khẩu, thường phải reset database cục bộ.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_GREEN}Gợi ý:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  - Nếu chỉ test cá nhân: có thể Enter để dùng admin.
${C_CYAN}${C_BOLD}║${C_RESET}  - Nếu chạy thật trên domain public: nên đặt mật khẩu mạnh.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}

EOF
}

print_jwt_guide() {
  cat <<EOF

${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗
║  🧬 BƯỚC 3: JWT SECRET - KHÓA BẢO MẬT PHIÊN ĐĂNG NHẬP     ║
╠══════════════════════════════════════════════════════════════╣${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  JWT Secret là chuỗi bí mật dùng để ký / mã hóa phiên
${C_CYAN}${C_BOLD}║${C_RESET}  đăng nhập. Người dùng bình thường không cần tự nghĩ.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  Script đã tự sinh một chuỗi ngẫu nhiên an toàn.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_GREEN}Khuyến nghị:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  - Chọn [1] dùng chuỗi tự sinh.
${C_CYAN}${C_BOLD}║${C_RESET}  - Chỉ chọn [2] nếu bạn thật sự muốn dùng secret riêng.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}

EOF
}

print_port_guide() {
  cat <<EOF

${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗
║  🔌 BƯỚC 4: CHỌN PORT CHẠY 9ROUTER                         ║
╠══════════════════════════════════════════════════════════════╣${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  Port là cổng nội bộ trên điện thoại để 9Router chạy.
${C_CYAN}${C_BOLD}║${C_RESET}  Cloudflare Tunnel sẽ trỏ từ domain public về port này.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_GREEN}Khuyến nghị:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  - Dùng mặc định 30128 để tránh xung đột.
${C_CYAN}${C_BOLD}║${C_RESET}  - Chỉ đổi nếu bạn biết port đó đang bị app khác chiếm.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}

EOF
}

print_cloudflare_guide() {
  cat <<EOF

${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗
║  ☁️  BƯỚC CLOUDFLARE: ĐĂNG NHẬP VÀ TẠO TUNNEL              ║
╠══════════════════════════════════════════════════════════════╣${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  Sắp tới script sẽ chạy: cloudflared tunnel login
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_YELLOW}${C_BOLD}Bạn cần làm thủ công đúng các bước này:${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  1. Termux sẽ hiện một link bắt đầu bằng:
${C_CYAN}${C_BOLD}║${C_RESET}     https://dash.cloudflare.com/...
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  2. Copy link đó.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  3. Mở Chrome / trình duyệt trên điện thoại hoặc máy tính.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  4. Dán link vào trình duyệt và đăng nhập Cloudflare.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  5. Chọn domain: ${C_GREEN}${DOMAIN}${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  6. Bấm Authorize.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  7. Quay lại Termux. Khi thấy thông báo đăng nhập
${C_CYAN}${C_BOLD}║${C_RESET}     thành công là xong.
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}  ${C_RED}${C_BOLD}Không tắt Termux trong lúc đăng nhập.${C_RESET}
${C_CYAN}${C_BOLD}║${C_RESET}
${C_CYAN}${C_BOLD}╚══════════════════════════════════════════════════════════════╝${C_RESET}

EOF
}

# ==============================================================================
# Validation and input
# ==============================================================================

normalize_domain() {
  local d="$1"
  d="$(printf '%s' "$d" | tr -d '[:space:]')"
  d="${d#http://}"
  d="${d#https://}"
  d="${d%%/*}"
  d="${d%.}"
  printf '%s' "$d"
}

validate_domain() {
  local d="$1"
  [ -n "$d" ] || return 1
  printf '%s' "$d" | grep -Eq '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$'
}

validate_port() {
  local p="$1"
  printf '%s' "$p" | grep -Eq '^[0-9]+$' || return 1
  [ "$p" -ge 1024 ] && [ "$p" -le 65535 ]
}

generate_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex 32
  elif command -v node >/dev/null 2>&1; then
    node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
  else
    date +%s%N | sha256sum | awk '{print $1}'
  fi
}

collect_inputs() {
  section "THU THẬP THÔNG TIN CÀI ĐẶT"

  print_domain_guide
  while true; do
    printf '%b' "${C_BOLD}Nhập tên miền của bạn: ${C_RESET}"
    read -r DOMAIN || true
    DOMAIN="$(normalize_domain "$DOMAIN")"

    if validate_domain "$DOMAIN"; then
      DOMAIN_URL="https://$DOMAIN"
      success "Tên miền hợp lệ: $DOMAIN_URL"
      break
    fi

    error "Tên miền không hợp lệ."
    say "Ví dụ đúng: website.com hoặc bot.website.com"
    say "Vui lòng nhập lại, không kèm https:// và không kèm /path."
    say ""
  done

  print_password_guide
  printf '%b' "${C_BOLD}Nhập mật khẩu ban đầu (Enter = ${DEFAULT_PASSWORD}): ${C_RESET}"
  read -r INITIAL_PASSWORD || true
  INITIAL_PASSWORD="${INITIAL_PASSWORD:-$DEFAULT_PASSWORD}"
  success "Đã nhận mật khẩu ban đầu. Hãy tự ghi nhớ mật khẩu này."

  print_jwt_guide
  local generated_secret
  generated_secret="$(generate_secret)"
  say "${C_GREEN}JWT Secret tự sinh:${C_RESET} ${generated_secret:0:12}...${generated_secret: -8}"
  say ""
  printf '%b' "${C_BOLD}Chọn [1] dùng secret tự sinh, [2] tự nhập (Enter = 1): ${C_RESET}"
  local secret_choice
  read -r secret_choice || true
  secret_choice="${secret_choice:-1}"

  if [ "$secret_choice" = "2" ]; then
    while true; do
      printf '%b' "${C_BOLD}Nhập JWT Secret riêng của bạn (tối thiểu 32 ký tự): ${C_RESET}"
      read -r JWT_SECRET || true
      if [ "${#JWT_SECRET}" -ge 32 ]; then
        success "Đã nhận JWT Secret riêng."
        break
      fi
      error "JWT Secret quá ngắn. Vui lòng nhập tối thiểu 32 ký tự."
    done
  else
    JWT_SECRET="$generated_secret"
    success "Sẽ dùng JWT Secret tự sinh."
  fi

  print_port_guide
  while true; do
    printf '%b' "${C_BOLD}Nhập port nội bộ (Enter = ${DEFAULT_PORT}): ${C_RESET}"
    read -r PORT || true
    PORT="${PORT:-$DEFAULT_PORT}"

    if validate_port "$PORT"; then
      success "Port hợp lệ: $PORT"
      break
    fi

    error "Port không hợp lệ. Hãy nhập số từ 1024 đến 65535."
  done

  say ""
  say "${C_CYAN}${C_BOLD}╔══════════════════════════════════════════════════════════════╗"
  say "║  📋 XÁC NHẬN THÔNG TIN CÀI ĐẶT                             ║"
  say "╚══════════════════════════════════════════════════════════════╝${C_RESET}"
  say "  Domain public:      ${C_GREEN}${DOMAIN_URL}${C_RESET}"
  say "  Initial password:   ${C_GREEN}${INITIAL_PASSWORD}${C_RESET}"
  say "  Port nội bộ:        ${C_GREEN}${PORT}${C_RESET}"
  say "  Tunnel name:        ${C_GREEN}${TUNNEL_NAME}${C_RESET}"
  say "  GitHub repo:        ${C_GREEN}${REPO_URL}${C_RESET}"
  say "  Branch:             ${C_GREEN}${BRANCH}${C_RESET}"
  say "  App directory:      ${C_GREEN}${APP_DIR}${C_RESET}"
  say "  Source directory:   ${C_GREEN}${SRC_DIR}${C_RESET}"
  say "  JWT Secret:         ${C_GREEN}${JWT_SECRET:0:8}...${JWT_SECRET: -8}${C_RESET}"
  say ""
  warn "Quá trình build sẽ mất thời gian và có thể làm điện thoại nóng."
  warn "Hãy cắm sạc, không khóa Termux, không đổi mạng giữa chừng."

  if ! ask_yes_no "Bắt đầu cài đặt với thông tin trên?" "N"; then
    die "Người dùng đã hủy cài đặt."
  fi
}

# ==============================================================================
# System setup
# ==============================================================================

run_pkg_update() {
  section "PHASE 1/7 - CÀI MÔI TRƯỜNG TERMUX"
  info "Script sẽ cập nhật kho package và cài các công cụ cần thiết."
  warn "Nếu Termux hỏi về file cấu hình kiểu [default=N], hãy nhập N rồi Enter."
  pause_enter

  pkg update -y || die "pkg update thất bại. Kiểm tra kết nối mạng hoặc repo Termux."
  pkg upgrade -y || warn "pkg upgrade có lỗi nhẹ, script sẽ tiếp tục nếu package chính vẫn cài được."

  info "Cài package: git nodejs-lts python make clang openssl tmux nano unzip coreutils cloudflared termux-api"
  pkg install -y \
    git \
    nodejs-lts \
    python \
    make \
    clang \
    openssl \
    tmux \
    nano \
    unzip \
    coreutils \
    cloudflared \
    termux-api || die "Cài package Termux thất bại."

  termux-wake-lock 2>/dev/null || warn "Không chạy được termux-wake-lock. Nếu chưa cài Termux:API app thì có thể bỏ qua."
  success "Môi trường Termux đã sẵn sàng."
}

setup_storage() {
  section "PHASE 2/7 - QUYỀN BỘ NHỚ VÀ KIỂM TRA CÀI ĐẶT CŨ"
  info "Termux cần quyền bộ nhớ để bạn dễ copy log / backup nếu cần."
  say ""
  say "${C_YELLOW}${C_BOLD}Khi Android hiện hộp thoại xin quyền:${C_RESET}"
  say "  1. Bấm Allow / Cho phép"
  say "  2. Quay lại Termux"
  say ""
  pause_enter

  termux-setup-storage || warn "termux-setup-storage không chạy được hoặc người dùng chưa cấp quyền. Script vẫn tiếp tục."

  if [ -d "$APP_DIR" ] || [ -d "$SRC_DIR" ]; then
    warn "Phát hiện thư mục cài đặt hoặc source cũ:"
    [ -d "$APP_DIR" ] && say "  - App:    $APP_DIR"
    [ -d "$SRC_DIR" ] && say "  - Source: $SRC_DIR"
    say ""
    if ask_yes_no "Bạn có muốn backup cấu hình cũ và cài lại sạch không?" "Y"; then
      local stamp backup_dir
      stamp="$(date '+%Y%m%d-%H%M%S')"
      backup_dir="$BACKUP_ROOT/phone-install-backup-$stamp"
      mkdir -p "$backup_dir"

      if [ -d "$APP_DIR" ]; then
        info "Backup file cấu hình cũ vào $backup_dir"
        for item in ".env" "cloudflared-config.yml" "start-all.sh" "boot-start.sh"; do
          [ -e "$APP_DIR/$item" ] && cp -a "$APP_DIR/$item" "$backup_dir/" || true
        done
      fi

      tmux kill-session -t 9router 2>/dev/null || true
      tmux kill-session -t tunnel 2>/dev/null || true
      chmod -R 777 "$APP_DIR/node_modules" 2>/dev/null || true
      rm -rf "$APP_DIR" "$DEPLOY_TMP"
      success "Đã backup cấu hình cũ và dọn app deploy."
    else
      die "Đã dừng để tránh ghi đè cài đặt cũ."
    fi
  fi
}

# ==============================================================================
# Build and deploy
# ==============================================================================

clone_source() {
  section "PHASE 3/7 - TẢI MÃ NGUỒN MỚI NHẤT TỪ GITHUB"
  info "Repository: $REPO_URL"
  info "Branch: $BRANCH"

  if [ -d "$SRC_DIR/.git" ]; then
    info "Đã có source cũ. Đang cập nhật..."
    git -C "$SRC_DIR" fetch --depth 1 origin "$BRANCH" || die "Không fetch được source từ GitHub."
    git -C "$SRC_DIR" reset --hard "origin/$BRANCH" || die "Không reset được source về bản mới nhất."
    git -C "$SRC_DIR" clean -fd || true
  else
    rm -rf "$SRC_DIR"
    git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$SRC_DIR" || die "Clone source từ GitHub thất bại."
  fi

  local commit
  commit="$(git -C "$SRC_DIR" rev-parse HEAD 2>/dev/null || true)"
  success "Đã tải source 9Router: ${commit:-unknown}"
}

patch_termux_next_config() {
  info "Đang vá next.config.mjs để build được trên Android/Termux khi thiếu better-sqlite3..."
  local config_file="$SRC_DIR/next.config.mjs"
  [ -f "$config_file" ] || die "Không tìm thấy $config_file"
  grep -q "Termux optional native module patch: better-sqlite3" "$config_file" && {
    success "next.config.mjs đã có patch Termux."
    return 0
  }
  python - "$config_file" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()
old = '''  webpack: (config, { isServer }) => {
    // Ignore fs/path modules in browser bundle
    if (!isServer) {
'''
new = '''  webpack: (config, { isServer }) => {
    // Termux optional native module patch: better-sqlite3 may be absent on Android.
    // Keep it external so webpack does not resolve it during build; runtime falls
    // back to node:sqlite/sql.js via src/lib/db/driver.js.
    if (isServer) {
      config.externals = config.externals || [];
      config.externals.push({
        "better-sqlite3": "commonjs better-sqlite3",
      });
    }

    // Ignore fs/path modules in browser bundle
    if (!isServer) {
'''
if old not in text:
    raise SystemExit("Không tìm thấy đoạn webpack config cần vá trong next.config.mjs")
path.write_text(text.replace(old, new, 1))
PY
  success "Đã vá next.config.mjs cho build Termux."
}

write_env_to_source() {
  section "PHASE 4/7 - TẠO FILE CẤU HÌNH .ENV"
  info "Đang tạo .env.production trong source để build với domain đúng."

  cat > "$SRC_DIR/.env.production" <<EOF
JWT_SECRET=$JWT_SECRET
INITIAL_PASSWORD=$INITIAL_PASSWORD
DATA_DIR=/data/data/com.termux/files/home/.9router
PORT=$PORT
NODE_ENV=production
HOSTNAME=0.0.0.0
CLOUD_URL=$DOMAIN_URL
NEXT_PUBLIC_CLOUD_URL=$DOMAIN_URL
BASE_URL=$DOMAIN_URL
NEXT_PUBLIC_BASE_URL=$DOMAIN_URL
NEXTAUTH_URL=$DOMAIN_URL
AUTH_URL=$DOMAIN_URL
AUTH_COOKIE_SECURE=true
ENABLE_REQUEST_LOGS=false
OBSERVABILITY_ENABLED=false
EOF

  success "Đã tạo .env.production."
}

build_source() {
  section "PHASE 5/7 - CÀI DEPENDENCIES VÀ BUILD 9ROUTER"
  warn "Bước này lâu nhất. Trên điện thoại yếu có thể mất 10-30 phút."
  warn "Nếu build bị kill do thiếu RAM, hãy đóng app khác và chạy lại script."
  pause_enter

  cd "$SRC_DIR"

  export NEXT_TELEMETRY_DISABLED=1
  export NODE_OPTIONS="${NODE_OPTIONS:---max-old-space-size=3072}"

  info "Đang chạy npm install..."
  npm install --no-audit --no-fund || die "npm install thất bại."

  info "Đang chạy npm run build..."
  npm run build || die "Build 9Router thất bại."

  [ -d "$SRC_DIR/.next/standalone" ] || die "Không tìm thấy output .next/standalone sau khi build."
  success "Build hoàn tất."
}

make_deploy_package() {
  info "Đang đóng gói bản chạy standalone..."
  rm -rf "$DEPLOY_TMP"
  mkdir -p "$DEPLOY_TMP"

  cp -a "$SRC_DIR/.next/standalone/." "$DEPLOY_TMP/"

  mkdir -p "$DEPLOY_TMP/.next"
  [ -d "$SRC_DIR/.next/static" ] && cp -a "$SRC_DIR/.next/static" "$DEPLOY_TMP/.next/static"
  [ -d "$SRC_DIR/public" ] && cp -a "$SRC_DIR/public" "$DEPLOY_TMP/public"

  for item in \
    "custom-server.js" \
    "package.json" \
    "9router-update.sh"; do
    [ -e "$SRC_DIR/$item" ] && cp -a "$SRC_DIR/$item" "$DEPLOY_TMP/$item"
  done

  [ -d "$SRC_DIR/open-sse" ] && cp -a "$SRC_DIR/open-sse" "$DEPLOY_TMP/open-sse"

  if [ -d "$SRC_DIR/src/mitm" ]; then
    mkdir -p "$DEPLOY_TMP/src"
    cp -a "$SRC_DIR/src/mitm" "$DEPLOY_TMP/src/mitm"
  fi

  for dir in "scripts" "cli" "skills" "i18n" "docs"; do
    [ -d "$SRC_DIR/$dir" ] && cp -a "$SRC_DIR/$dir" "$DEPLOY_TMP/$dir"
  done

  cp -a "$SRC_DIR/.env.production" "$DEPLOY_TMP/.env"
  success "Đã đóng gói deploy."
}

create_runtime_scripts() {
  info "Đang tạo start-all.sh và boot-start.sh..."

  cat > "$DEPLOY_TMP/start-all.sh" <<EOF
#!/data/data/com.termux/files/usr/bin/bash
set -e

APP_DIR="\$HOME/9router"
cd "\$APP_DIR"

termux-wake-lock 2>/dev/null || true

if [ -f .env ]; then
  set -a
  . ./.env
  set +a
fi

export CLOUD_URL="$DOMAIN_URL"
export NEXT_PUBLIC_CLOUD_URL="$DOMAIN_URL"
export BASE_URL="$DOMAIN_URL"
export NEXT_PUBLIC_BASE_URL="$DOMAIN_URL"
export NEXTAUTH_URL="$DOMAIN_URL"
export AUTH_URL="$DOMAIN_URL"
export PORT="$PORT"
export HOSTNAME="0.0.0.0"

tmux kill-session -t 9router 2>/dev/null || true
tmux kill-session -t tunnel 2>/dev/null || true

echo "1. Starting 9Router on port $PORT..."
tmux new-session -d -s 9router "cd \$APP_DIR && node custom-server.js"

echo "Waiting for 9Router to boot..."
sleep 6

echo "2. Starting Cloudflare Tunnel..."
tmux new-session -d -s tunnel "cloudflared tunnel run $TUNNEL_NAME"

echo "=========================================="
echo "✅ 9Router is running"
echo "🌐 URL: $DOMAIN_URL"
echo ""
echo "View app logs:    tmux attach -t 9router"
echo "View tunnel logs: tmux attach -t tunnel"
echo "Detach tmux:      Ctrl+B, then D"
echo "Restart:          bash ~/9router/start-all.sh"
echo "=========================================="
EOF

  cat > "$DEPLOY_TMP/boot-start.sh" <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
termux-wake-lock 2>/dev/null || true
sleep 10
bash /data/data/com.termux/files/home/9router/start-all.sh
EOF

  chmod +x "$DEPLOY_TMP/start-all.sh" "$DEPLOY_TMP/boot-start.sh"
  success "Đã tạo script khởi động."
}

deploy_app() {
  section "PHASE 6/7 - DEPLOY APP VÀ CÀI PRODUCTION MODULES"
  make_deploy_package
  create_runtime_scripts

  info "Đang copy vào $APP_DIR..."
  mkdir -p "$APP_DIR"
  chmod -R 777 "$APP_DIR/node_modules" 2>/dev/null || true
  rm -rf \
    "$APP_DIR/.next" \
    "$APP_DIR/node_modules" \
    "$APP_DIR/public" \
    "$APP_DIR/open-sse" \
    "$APP_DIR/src/mitm" \
    "$APP_DIR/scripts" \
    "$APP_DIR/cli" \
    "$APP_DIR/skills" \
    "$APP_DIR/i18n" \
    "$APP_DIR/docs" \
    "$APP_DIR/server.js" \
    "$APP_DIR/custom-server.js" \
    "$APP_DIR/package.json"

  cp -a "$DEPLOY_TMP/." "$APP_DIR/"
  chmod +x "$APP_DIR"/*.sh 2>/dev/null || true

  cd "$APP_DIR"
  info "Đang chạy npm install --production trong app deploy..."
  npm install --production --no-audit --no-fund || warn "npm install production có lỗi. App có thể vẫn chạy nếu standalone đã đủ module."

  info "Thử cài better-sqlite3 native. Nếu lỗi, 9Router thường vẫn có fallback sql.js."
  npm_config_build_from_source=true npm install better-sqlite3 --no-audit --no-fund || warn "better-sqlite3 cài không thành công. Có thể bỏ qua nếu app dùng fallback."

  success "Deploy app hoàn tất."
}

# ==============================================================================
# Cloudflare
# ==============================================================================

cloudflare_login_if_needed() {
  section "PHASE 7/7 - CẤU HÌNH CLOUDFLARE TUNNEL"
  print_cloudflare_guide

  mkdir -p "$HOME/.cloudflared"

  if ls "$HOME/.cloudflared"/*.pem >/dev/null 2>&1; then
    success "Đã thấy chứng chỉ Cloudflare login trong ~/.cloudflared."
    if ask_yes_no "Bạn có muốn bỏ qua bước cloudflared tunnel login không?" "Y"; then
      return 0
    fi
  fi

  pause_enter
  cloudflared tunnel login || die "Cloudflare login thất bại. Hãy kiểm tra bạn đã authorize đúng domain trên trình duyệt."
  success "Cloudflare login hoàn tất."
}

create_or_get_tunnel() {
  info "Đang kiểm tra tunnel tên: $TUNNEL_NAME"

  local existing_id
  existing_id="$(cloudflared tunnel list 2>/dev/null | awk -v name="$TUNNEL_NAME" '$0 ~ name {print $1; exit}' || true)"

  if [ -n "$existing_id" ] && printf '%s' "$existing_id" | grep -Eq '^[0-9a-fA-F-]{20,}$'; then
    TUNNEL_ID="$existing_id"
    success "Dùng tunnel đã có: $TUNNEL_NAME ($TUNNEL_ID)"
    return 0
  fi

  info "Chưa có tunnel. Đang tạo tunnel mới..."
  local create_output
  create_output="$(cloudflared tunnel create "$TUNNEL_NAME" 2>&1)" || {
    say "$create_output"
    die "Tạo Cloudflare Tunnel thất bại."
  }

  say "$create_output"

  TUNNEL_ID="$(printf '%s\n' "$create_output" | grep -Eo '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' | head -n 1 || true)"

  if [ -z "$TUNNEL_ID" ]; then
    TUNNEL_ID="$(cloudflared tunnel list 2>/dev/null | awk -v name="$TUNNEL_NAME" '$0 ~ name {print $1; exit}' || true)"
  fi

  [ -n "$TUNNEL_ID" ] || die "Không tự đọc được Tunnel ID. Hãy chạy 'cloudflared tunnel list' để kiểm tra."
  success "Đã tạo tunnel: $TUNNEL_NAME ($TUNNEL_ID)"
}

write_cloudflare_config() {
  info "Đang tạo Cloudflare config cho domain $DOMAIN..."

  cat > "$APP_DIR/cloudflared-config.yml" <<EOF
tunnel: $TUNNEL_ID
credentials-file: /data/data/com.termux/files/home/.cloudflared/$TUNNEL_ID.json

ingress:
  - hostname: $DOMAIN
    service: http://localhost:$PORT
  - hostname: "*.$DOMAIN"
    service: http://localhost:$PORT
  - service: http_status:404
EOF

  cp "$APP_DIR/cloudflared-config.yml" "$HOME/.cloudflared/config.yml"
  success "Đã ghi config: ~/.cloudflared/config.yml"
}

route_dns() {
  info "Đang tạo DNS route: $DOMAIN -> $TUNNEL_NAME"
  if cloudflared tunnel route dns "$TUNNEL_NAME" "$DOMAIN"; then
    success "Đã tạo DNS route cho $DOMAIN."
  else
    warn "Tạo DNS route có lỗi. Có thể record đã tồn tại hoặc Cloudflare chưa Active."
    warn "Bạn có thể thử lại thủ công:"
    say "  cloudflared tunnel route dns $TUNNEL_NAME $DOMAIN"
  fi
}

setup_termux_boot() {
  info "Đang cấu hình tự khởi động qua Termux:Boot nếu có cài app Termux:Boot..."
  mkdir -p "$HOME/.termux/boot"
  cp "$APP_DIR/boot-start.sh" "$HOME/.termux/boot/boot-start.sh"
  chmod +x "$HOME/.termux/boot/boot-start.sh"
  success "Đã copy boot script vào ~/.termux/boot/boot-start.sh"
  warn "Để tự chạy sau khi khởi động điện thoại, hãy cài thêm app Termux:Boot từ F-Droid và mở app đó ít nhất 1 lần."
}

# ==============================================================================
# Start and verify
# ==============================================================================

start_services() {
  section "KHỞI CHẠY 9ROUTER"
  tmux kill-session -t 9router 2>/dev/null || true
  tmux kill-session -t tunnel 2>/dev/null || true

  bash "$APP_DIR/start-all.sh"

  info "Đợi dịch vụ ổn định..."
  sleep 8

  if tmux has-session -t 9router 2>/dev/null; then
    success "tmux session 9router đang chạy."
  else
    warn "tmux session 9router chưa chạy. Xem log bằng: tmux attach -t 9router"
  fi

  if tmux has-session -t tunnel 2>/dev/null; then
    success "tmux session tunnel đang chạy."
  else
    warn "tmux session tunnel chưa chạy. Xem log bằng: tmux attach -t tunnel"
  fi
}

save_install_info() {
  local commit
  commit="$(git -C "$SRC_DIR" rev-parse HEAD 2>/dev/null || true)"

  cat > "$INSTALL_INFO" <<EOF
9Router Fresh Install Info
Generated: $(date '+%Y-%m-%d %H:%M:%S')

Domain: $DOMAIN_URL
Domain raw: $DOMAIN
Initial password: $INITIAL_PASSWORD
Port: $PORT
Tunnel name: $TUNNEL_NAME
Tunnel ID: $TUNNEL_ID

Repo: $REPO_URL
Branch: $BRANCH
Commit: ${commit:-unknown}

App dir: $APP_DIR
Source dir: $SRC_DIR
Cloudflared config: $HOME/.cloudflared/config.yml

Useful commands:
- Start / restart all:
  bash ~/9router/start-all.sh

- View 9Router logs:
  tmux attach -t 9router

- View tunnel logs:
  tmux attach -t tunnel

- Detach from tmux:
  Ctrl+B, then D

- Stop all:
  tmux kill-session -t 9router
  tmux kill-session -t tunnel

- Update later:
  bash ~/9router/9router-update.sh --force
EOF
}

final_summary() {
  section "HOÀN TẤT CÀI ĐẶT"
  save_install_info

  say "${C_GREEN}${C_BOLD}✅ 9Router đã được cài đặt và khởi chạy.${C_RESET}"
  say ""
  say "${C_BOLD}Thông tin truy cập:${C_RESET}"
  say "  🌐 Website:          ${C_GREEN}${DOMAIN_URL}${C_RESET}"
  say "  🔐 Mật khẩu ban đầu: ${C_GREEN}${INITIAL_PASSWORD}${C_RESET}"
  say "  🔌 Port nội bộ:      ${C_GREEN}${PORT}${C_RESET}"
  say ""
  say "${C_BOLD}Lệnh quản lý:${C_RESET}"
  say "  Restart app + tunnel: ${C_CYAN}bash ~/9router/start-all.sh${C_RESET}"
  say "  Xem log app:          ${C_CYAN}tmux attach -t 9router${C_RESET}"
  say "  Xem log tunnel:       ${C_CYAN}tmux attach -t tunnel${C_RESET}"
  say "  Thoát log tmux:       ${C_CYAN}Ctrl+B, sau đó bấm D${C_RESET}"
  say "  Update bản mới:       ${C_CYAN}bash ~/9router/9router-update.sh --force${C_RESET}"
  say ""
  say "${C_BOLD}File thông tin cài đặt:${C_RESET}"
  say "  $INSTALL_INFO"
  say ""
  warn "Nếu domain chưa mở được ngay, hãy chờ DNS Cloudflare cập nhật 1-5 phút."
  warn "Nếu gặp 502 Bad Gateway, kiểm tra app log: tmux attach -t 9router"
}

# ==============================================================================
# Main
# ==============================================================================

main() {
  need_termux
  banner

  if ! ask_yes_no "Bạn đã cài Termux từ F-Droid và đang sẵn sàng cài 9Router?" "Y"; then
    die "Hãy cài Termux từ F-Droid, mở Termux rồi chạy lại script."
  fi

  collect_inputs
  run_pkg_update
  setup_storage
  clone_source
  patch_termux_next_config
  write_env_to_source
  build_source
  deploy_app
  cloudflare_login_if_needed
  create_or_get_tunnel
  write_cloudflare_config
  route_dns
  setup_termux_boot
  start_services
  final_summary
}

main "$@"