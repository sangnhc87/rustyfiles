# rustyfiles cho macOS 15 (bản cộng đồng, không chính thức)

Dựa trên [gelenmedya/rustyfiles](https://github.com/gelenmedya/rustyfiles) v1.0.6 của Özer Güzel,
giấy phép MIT. Bản chính thức cần macOS 26; nhánh này chạy trên macOS 15.
Đây là bản thử nghiệm: hãy sao lưu file quan trọng. Mới thử trên MacBook Pro Intel, macOS 15.7.9.

## Khác bản gốc
- Hiệu ứng Liquid Glass được thay bằng hiệu ứng mờ và nền chuyển màu.
- Biểu tượng nhiều màu, màu nhấn tím, vệt chọn có độ nảy, đổi thư mục mờ dần.
- Xem nhanh: Space hoặc Shift+Space; Option+Space xem toàn màn hình.
- Chuột phải vào PDF / ảnh → **Công cụ PDF**: gộp, tách từng trang, xoay, ảnh thành PDF. Tệp gốc giữ nguyên.
- Nếu lúc build máy có bản `dist` của Sang PDF Studio (biến `PDF_STUDIO_DIST`, hoặc ghi đường dẫn vào tệp `macos/pdfstudio.local`), ứng dụng có thêm
  mục **Sửa bằng Sang PDF Studio**. Sang PDF Studio không thuộc repo này và không theo giấy phép MIT.

## Cài đặt
Cần [Rust](https://rustup.rs) 1.95 trở lên và Command Line Tools có SDK macOS 26.

```bash
git clone -b macos15-custom https://github.com/sangnhc87/rustyfiles.git
```

```bash
bash rustyfiles/scripts/install-mac15.sh
```

Bản tự build chỉ có chữ ký tạm (ad-hoc) và không tự cập nhật.
