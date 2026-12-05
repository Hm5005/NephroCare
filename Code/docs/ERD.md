# Logical ERD

```mermaid
erDiagram
    Patients ||--o{ DialysisSessions : has
    Patients ||--o{ PatientDoctorAssignments : assigned_to
    Patients ||--o{ PatientStatusHistory : status_changes
    Patients ||--o{ PatientOutcomeEvents : outcomes
    Staff ||--o{ PatientDoctorAssignments : doctor
    Staff ||--o{ DialysisSessions : responsible_doctor
    DialysisSessions ||--o{ SessionReadings : readings
    DialysisSessions ||--o{ SessionMedications : medications
    DialysisSessions ||--o{ LabOrders : lab_requests
    DialysisSessions ||--|| DialysisPrescriptions : prescription
    LabOrders ||--o{ LabOrderTests : tests
    LabOrderTests ||--o| LabResults : result
    LabResults ||--o{ LabResultComponents : composite_values
    LabResults ||--o{ LabResultAttachments : files
    LabTests ||--o{ LabOrderTests : requested
    LabTests ||--o{ LabTestComponents : components
    Users ||--o{ UserRoles : has
    Roles ||--o{ UserRoles : assigned
    Roles ||--o{ RolePermissions : grants
    Permissions ||--o{ RolePermissions : included
```

## Core Relationships
- Patient is the center of the EMR.
- Sessions are the operational anchor for dialysis care.
- Lab orders are tied to sessions and therefore to the patient timeline.
- Doctor assignment is historical, not a single overwritten field.
- Patient outcome is formal and auditable.
