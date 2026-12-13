# ศึกเรือรบ (Battle-ship)

แอป Android เขียนด้วย Flutter (Dart) โดยแสดงเกม HTML ใน `assets/game/index.html`

## ตั้งค่าครั้งแรก
ไปที่ Settings > Secrets and variables > Actions > New repository secret แล้วเพิ่ม 2 ตัว

| Name | ค่า |
|---|---|
| `KEYSTORE_BASE64` | ข้อความ base64 ของกุญแจเซ็นแอป |
| `KEYSTORE_PASSWORD` | รหัสผ่านของกุญแจ |

จากนั้นไปที่ Actions > Build APK > Run workflow ไฟล์ APK จะอยู่ในหน้า Releases

**เก็บกุญแจกับรหัสผ่านไว้ให้ดี** ถ้าหาย แอปเวอร์ชันใหม่จะติดตั้งทับของเดิมไม่ได้ และห้ามอัปโหลดกุญแจเข้า repo

## ออกเวอร์ชันใหม่
1. แทนที่ `assets/game/index.html` ด้วยเกมตัวใหม่
2. เพิ่มเลข `version:` ใน `pubspec.yaml`
3. push ขึ้น `main` แอปของผู้เล่นจะแจ้งเตือนอัปเดตเมื่อเปิดครั้งถัดไป

## ข้อควรรู้
- ห้ามเปลี่ยน `gameOrigin` ใน `lib/main.dart` และชื่อแพ็กเกจ `com.namlight.battle_ship` ไม่อย่างนั้นข้อมูลผู้เล่นจะหาย
- การเล่นกับเพื่อนใช้รหัส 6 หลัก (ปุ่ม QR ถูกซ่อนในแอป)
