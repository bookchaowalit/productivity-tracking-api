# 06 — C4 Container

เจ้าของข้อมูลติดตามรายการ (อนิเมะ มังงะ หนังสือ) ของ productivity-tracking-web ขั้นตอนธุรกิจอยู่ใน [01](01-business-process.md)

อ่านจาก commit `be7241b3ea` เมื่อ 2026-12-31

```mermaid
flowchart TB
  WEB["productivity-tracking-web: ผู้ใช้เข้าด้วย NextAuth"]
  ID["platform-identity: ออก token ให้เว็บ"]
  GW["edge gateway: /v1/tracking"]
  subgraph RW["Railway project productivity-tracking-api"]
    API["tracking-api: FastAPI, /health, /readyz, หลับเมื่อไม่มีคนใช้"]
  end
  DBT["tracking-db: migrate, import ในเครื่องของเจ้าของ"]
  DB[("Neon Postgres schema tracking")]
  WEB -->|client_credentials| ID
  WEB -->|HTTPS, token ของเว็บ, user id ในเส้นทาง| GW
  GW -->|ลายเซ็นของ gateway| API
  API -->|role tracking_api, ผ่าน pooler| DB
  DBT -->|URL ของเจ้าของฐานข้อมูล| DB
```

## ส่วนประกอบ

| ส่วน | รันที่ไหน | ทำอะไร |
|---|---|---|
| `tracking-api` | Railway | อ่าน เพิ่ม แก้ ลบรายการของผู้ใช้ และส่งออกหรือลบข้อมูลส่วนตัว |
| `tracking-db` | เครื่องของเจ้าของ | รัน migration และย้ายข้อมูลจากตารางเดิมของเว็บ |

## ข้อมูล

- `tracking.items` รายการที่ใช้ร่วมกันทุกคน ไม่มี id ผู้ใช้
- `tracking.user_tracking`, `tracking.notes` ของผู้ใช้แต่ละคน
- `tracking.activity_log` หนึ่งแถวต่อการเปลี่ยน ใน transaction เดียวกัน
- `tracking.idempotency` กันเขียนซ้ำ
- แยกผู้ใช้ด้วยเงื่อนไขในคำสั่ง SQL ไม่ได้ใช้ row-level security ต่างจากบริการ life และ finance

## เมื่อบางส่วนล่ม

| ล่ม | ผล |
|---|---|
| ฐานข้อมูล Neon | ใช้ไม่ได้ `/readyz` ล้ม ส่วน `/health` ยังตอบปกติ |
| platform-identity | เว็บขอ token ใหม่ไม่ได้ token เดิมใช้ได้เฉพาะเมื่อ API ยังมีกุญแจตรวจที่โหลดไว้ ถ้า API หลับหรือเริ่มใหม่ระหว่างนั้นจะตอบ 401 |
| edge gateway | เว็บเข้าไม่ถึง API |

## ปล่อยและย้อนกลับ

การรวมเข้า `main` ไม่ปล่อยเอง ต้องสั่ง `railway up --ci` จาก `git archive` ของ commit ที่ CI ผ่าน ย้อนกลับด้วยการ redeploy รุ่นก่อนใน Railway ต้องรัน migration ก่อนรวม เพราะการปล่อยไม่รันให้

Sources: `README.md`, `.railway/railway.ts`, `migrations/`, `src/tracking_api/app.py`, `auth.py`, `db.py`, `gateway.py`, `server.py`
