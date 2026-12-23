# Inventory Management System

ระบบจัดการสต็อกสินค้าหลายสาขา ใช้ Supabase เป็นฐานข้อมูล และ GitHub เก็บซอร์สโค้ด

## สถานะเริ่มต้น
- ฐานข้อมูลหลัก: Supabase
- สาขาตั้งต้น: ยะลา, นราธิวาส, ปัตตานี
- ตารางสีและสินค้าเตรียมไว้สำหรับนำเข้าข้อมูลจากไฟล์ Excel
- รายการสินค้าและประวัติสต็อกเริ่มต้นเป็นค่าว่างตามที่ยืนยัน
- รองรับการรับสินค้าเข้า, ปรับยอด, ส่งสินค้าไปรีด, รับสินค้าจากรีด, โอนระหว่างสาขา และดูยอดคงเหลือ

## โครงสร้าง
- `supabase/migrations/202612230001_initial_inventory_schema.sql` — schema เริ่มต้น, RLS, views และข้อมูลสาขา
- `.env.example` — ชื่อตัวแปรแวดล้อมที่ frontend ต้องใช้ (ห้ามใส่ secret จริงใน Git)

## ติดตั้งฐานข้อมูล
1. เปิด Supabase Dashboard ของโปรเจกต์
2. ไปที่ SQL Editor
3. เปิดไฟล์ migration ด้านบน คัดลอกทั้งหมดไปวาง แล้วกด Run
4. ตรวจสอบตาราง `branches`, `colors`, `products`, `stock_batches`, `stock_movements`
5. ตรวจสอบว่า `stock_balances` และ `ironing_balances` แสดงเป็น views

## Environment variables
ตั้งค่าตาม `.env.example` ในเครื่องพัฒนาและระบบ deploy เท่านั้น อย่า commit key จริงลง GitHub

## ความปลอดภัย
- ใช้ Supabase Auth สำหรับผู้ใช้ที่ลงชื่อเข้าใช้
- ตารางเปิด Row Level Security (RLS)
- Publishable key ใช้ฝั่ง browser ได้ แต่การอนุญาตข้อมูลควบคุมด้วย RLS
- ห้ามใช้หรือเผยแพร่ `service_role` / secret key ใน frontend หรือ GitHub
- Repository ปัจจุบันเป็น Public; เปลี่ยนเป็น Private หากไม่ต้องการเปิดเผย source code

## หมายเหตุ
ก่อนเปิดใช้งานจริง ต้องเพิ่มระบบสิทธิ์แอดมิน/พนักงานตามบทบาท, validation ป้องกันยอดติดลบ, และทดสอบ workflow รับเข้า/ส่งรีด/รับคืน/โอนสาขา
