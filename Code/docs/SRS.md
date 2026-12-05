# NephroCare Enterprise SRS

## 1. Scope
NephroCare is an Arabic RTL enterprise healthcare system for nephrology and dialysis centers. It manages the full patient journey from registration, doctor assignment, dialysis scheduling, laboratory orders, session monitoring, medication, infection control, monthly evaluation, outcomes, archiving, and reporting.

## 2. User Roles
- Admin: system setup, users, roles, master data, audit, backup.
- Doctor: assigned patients, sessions, prescriptions, lab orders, results review, treatment decisions.
- Nurse: dialysis session execution, readings, attendance, medication administration, sample collection.
- Lab: pending orders, sample workflow, result entry, result approval.
- Pharmacy: medication dispensing, session medication, monthly medication bags.
- Management: dashboards, KPIs, reports.
- Infection Control: infection classification, isolation monitoring, infection reports.

## 3. Core Requirements
- Patient file stores demographic and administrative identity only.
- Dialysis session file stores infection type, responsible doctor, weekly schedule, treatment plan, prescription, session medications, readings, orders, and notes.
- Every patient can be assigned to a primary doctor with full historical transfer tracking.
- Doctors see only their assigned patients unless granted a cross-doctor permission.
- Lab orders are linked to dialysis sessions and visible in the lab queue.
- Lab supports single-result tests and composite multi-result profiles.
- Patient status changes are tracked historically with responsible doctor, reason, and notes.
- Death, transfer, improvement, transplant, and referral outcomes are recorded as formal events.

## 4. Patient Workflow
1. Register patient demographic file.
2. Assign patient to primary doctor.
3. Create dialysis session file with date, time, doctor, infection type, days, and plan.
4. Doctor requests lab tests from session context.
5. Lab receives request and enters results.
6. Doctor reviews results and updates treatment.
7. Patient timeline accumulates sessions, labs, medication, notes, outcomes, and archive documents.

## 5. Lab Workflow
Doctor Request -> Sample Collection -> Lab Pending -> Processing -> Result Entry -> Doctor Review -> Result Approval.

## 6. Patient Final States
- مستمر بالعلاج
- منتظم في الجلسات
- متوقف مؤقتا
- متغيب
- انتهى العلاج بتحسن
- وفاة
- انتقال إلى مركز غسيل آخر
- زراعة كلى
- تحويل لمستشفى آخر

## 7. Non-Functional Requirements
- SQL Server database.
- ASP.NET Core REST API.
- React TypeScript frontend.
- JWT authentication and RBAC.
- RTL native responsive UI.
- Audit-ready medical decisions.
- LAN-first deployment, hostable later.
- No physical deletion of medical records; use cancellation/status transitions.
