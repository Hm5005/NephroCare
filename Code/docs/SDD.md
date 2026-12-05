# NephroCare Software Design Document

## 1. Architecture
The system uses a modular multi-tier architecture:

- Frontend: React + TypeScript + Vite + Tailwind, Arabic RTL.
- Backend: ASP.NET Core Web API, JWT authentication, endpoint modules by domain.
- Database: SQL Server 2014 compatible schema using schemas: `core`, `dialysis`, `lab`, `pharmacy`, `inventory`, `ref`, `sec`, `audit`, `archive`.

## 2. Domain Modules
- `core`: patients, staff, doctor assignments, outcomes, patient status history.
- `dialysis`: sessions, prescriptions, readings, medications, orders, consumptions.
- `lab`: orders, order tests, samples, results, result components, attachments.
- `pharmacy`: medications, dispensing, monthly bags.
- `inventory`: items, batches, stock movements.
- `sec`: users, roles, permissions.

## 3. Security Design
- Passwords stored with BCrypt.
- JWT contains user id, staff id, roles, and permission claims.
- Backend enforces permissions per endpoint.
- Medical destructive operations are soft transitions: cancel, inactive, archived.

## 4. Doctor Assignment Design
`core.PatientDoctorAssignments` stores active and historical doctor-patient relationships. Current primary doctor is the assignment where `IsPrimary = 1` and `EndDate IS NULL`.

## 5. Patient Outcome Design
`core.PatientStatusHistory` records every patient status change. `core.PatientOutcomeEvents` records death, transfer, transplant, improvement, and referral details.

## 6. Lab Composite Test Design
Single tests store one result in `lab.LabResults`.

Composite tests are defined in:
- `ref.LabTests.IsComposite = 1`
- `ref.LabTestComponents`

Composite result values are stored in `lab.LabResultComponents` and optional files in `lab.LabResultAttachments`.

## 7. UI Design
Main screens are separated into list and form views:
- Patient list / patient form.
- Session list / session file form.
- Lab orders / lab order and result entry.
- Staff and users.

This separation keeps heavy medical forms focused and keeps list screens optimized for search and operations.
