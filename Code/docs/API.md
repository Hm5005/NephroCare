# API Documentation

## Auth
- `POST /api/auth/login`
- `GET /api/auth/me`

## Patients
- `GET /api/patients?search=`
- `GET /api/patients/{id}`
- `POST /api/patients`
- `PUT /api/patients/{id}`
- `DELETE /api/patients/{id}` soft-inactivates patient
- `POST /api/patients/{id}/smart-card`

## Dialysis Sessions
- `GET /api/sessions/lookups`
- `GET /api/sessions?search=&date=`
- `GET /api/sessions/{id}`
- `POST /api/sessions`
- `PUT /api/sessions/{id}`
- `DELETE /api/sessions/{id}` cancels session

## Laboratory
- `GET /api/lab/lookups`
- `GET /api/lab/orders?search=&status=`
- `GET /api/lab/orders/{id}`
- `POST /api/lab/orders`
- `PUT /api/lab/orders/{id}/results`
- `DELETE /api/lab/orders/{id}` cancels order

## Staff and Users
- `GET /api/staff/lookups`
- `GET /api/staff`
- `GET /api/staff/{id}`
- `POST /api/staff`
- `PUT /api/staff/{id}`
- `GET /api/users`
- `POST /api/users`
- `PUT /api/users/{id}`

## Planned Enterprise APIs
- `POST /api/patients/{id}/doctor-assignment`
- `POST /api/patients/{id}/status-change`
- `GET /api/patients/{id}/timeline`
- `GET /api/doctors/dashboard`
- `POST /api/lab/orders/{id}/approve`
- `POST /api/notifications`
- `GET /api/reports/kpi`
