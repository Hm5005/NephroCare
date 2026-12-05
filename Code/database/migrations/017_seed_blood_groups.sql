SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF NOT EXISTS (SELECT 1 FROM ref.BloodGroups WHERE BloodGroupCode = N'A+')
BEGIN
    INSERT INTO ref.BloodGroups (BloodGroupCode, IsActive)
    VALUES
        (N'A+', 1),
        (N'A-', 1),
        (N'B+', 1),
        (N'B-', 1),
        (N'AB+', 1),
        (N'AB-', 1),
        (N'O+', 1),
        (N'O-', 1);
END;

COMMIT TRANSACTION;

PRINT 'Blood groups reference data is ready.';
