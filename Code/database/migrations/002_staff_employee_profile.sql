/*
  NephroCareSys Migration 002
  Staff employee profile extension and mandatory user-to-staff link.
  Target DBMS: SQL Server 2014
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'ref.StaffCategories', N'U') IS NULL
BEGIN
    CREATE TABLE ref.StaffCategories (
        StaffCategoryID TINYINT NOT NULL CONSTRAINT PK_StaffCategories PRIMARY KEY,
        CategoryCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_StaffCategories_Code UNIQUE,
        CategoryNameAr NVARCHAR(100) NOT NULL,
        CategoryNameEn NVARCHAR(100) NULL,
        IsClinical BIT NOT NULL CONSTRAINT DF_StaffCategories_IsClinical DEFAULT(0),
        SortOrder INT NOT NULL CONSTRAINT DF_StaffCategories_Sort DEFAULT(0),
        IsActive BIT NOT NULL CONSTRAINT DF_StaffCategories_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.StaffCategories)
INSERT INTO ref.StaffCategories (StaffCategoryID, CategoryCode, CategoryNameAr, CategoryNameEn, IsClinical, SortOrder)
VALUES
(1, N'DOCTOR', N'طبيب', N'Doctor', 1, 1),
(2, N'NURSE', N'ممرض', N'Nurse', 1, 2),
(3, N'PARAMEDIC', N'مسعف', N'Paramedic', 1, 3),
(4, N'ADMINISTRATIVE', N'إداري', N'Administrative', 0, 4),
(5, N'LAB_TECHNICIAN', N'فني تحاليل', N'Lab Technician', 1, 5),
(6, N'RADIOLOGY_TECHNICIAN', N'فني أشعة', N'Radiology Technician', 1, 6),
(7, N'STORE_MANAGER', N'مسؤول مخزن', N'Store Manager', 0, 7),
(8, N'RECEPTION', N'استعلامات', N'Reception', 0, 8),
(9, N'OTHER', N'أخرى', N'Other', 0, 99);
GO

IF OBJECT_ID(N'ref.ContractTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.ContractTypes (
        ContractTypeID TINYINT NOT NULL CONSTRAINT PK_ContractTypes PRIMARY KEY,
        ContractCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_ContractTypes_Code UNIQUE,
        ContractNameAr NVARCHAR(100) NOT NULL,
        ContractNameEn NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_ContractTypes_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.ContractTypes)
INSERT INTO ref.ContractTypes (ContractTypeID, ContractCode, ContractNameAr, ContractNameEn)
VALUES
(1, N'APPOINTMENT', N'تعيين', N'Appointment'),
(2, N'CONTRACT', N'عقد', N'Contract'),
(3, N'COLLABORATOR', N'متعاون', N'Collaborator'),
(4, N'TEMPORARY', N'مؤقت', N'Temporary'),
(5, N'OTHER', N'أخرى', N'Other');
GO

IF OBJECT_ID(N'ref.SalaryTypes', N'U') IS NULL
BEGIN
    CREATE TABLE ref.SalaryTypes (
        SalaryTypeID TINYINT NOT NULL CONSTRAINT PK_SalaryTypes PRIMARY KEY,
        SalaryCode NVARCHAR(50) NOT NULL CONSTRAINT UQ_SalaryTypes_Code UNIQUE,
        SalaryNameAr NVARCHAR(100) NOT NULL,
        SalaryNameEn NVARCHAR(100) NULL,
        IsActive BIT NOT NULL CONSTRAINT DF_SalaryTypes_IsActive DEFAULT(1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM ref.SalaryTypes)
INSERT INTO ref.SalaryTypes (SalaryTypeID, SalaryCode, SalaryNameAr, SalaryNameEn)
VALUES
(1, N'FIXED', N'مرتب ثابت', N'Fixed Salary'),
(2, N'HOURLY', N'بنظام الساعات', N'Hourly'),
(3, N'SHIFT_BASED', N'حسب الورديات', N'Shift Based'),
(4, N'OTHER', N'أخرى', N'Other');
GO

IF COL_LENGTH('core.Staff', 'DateOfBirth') IS NULL
    ALTER TABLE core.Staff ADD DateOfBirth DATE NULL;
GO
IF COL_LENGTH('core.Staff', 'NationalNo') IS NULL
    ALTER TABLE core.Staff ADD NationalNo NVARCHAR(50) NULL;
GO
IF COL_LENGTH('core.Staff', 'AddressText') IS NULL
    ALTER TABLE core.Staff ADD AddressText NVARCHAR(500) NULL;
GO
IF COL_LENGTH('core.Staff', 'StaffCategoryID') IS NULL
    ALTER TABLE core.Staff ADD StaffCategoryID TINYINT NOT NULL CONSTRAINT DF_Staff_StaffCategory DEFAULT(9);
GO
IF COL_LENGTH('core.Staff', 'StaffAttribute') IS NULL
    ALTER TABLE core.Staff ADD StaffAttribute NVARCHAR(100) NULL;
GO
IF COL_LENGTH('core.Staff', 'AdditionalNotes') IS NULL
    ALTER TABLE core.Staff ADD AdditionalNotes NVARCHAR(1000) NULL;
GO
IF COL_LENGTH('core.Staff', 'HiringDate') IS NULL
    ALTER TABLE core.Staff ADD HiringDate DATE NULL;
GO
IF COL_LENGTH('core.Staff', 'JoiningDate') IS NULL
    ALTER TABLE core.Staff ADD JoiningDate DATE NULL;
GO
IF COL_LENGTH('core.Staff', 'ContractTypeID') IS NULL
    ALTER TABLE core.Staff ADD ContractTypeID TINYINT NOT NULL CONSTRAINT DF_Staff_ContractType DEFAULT(1);
GO
IF COL_LENGTH('core.Staff', 'PracticePermitDate') IS NULL
    ALTER TABLE core.Staff ADD PracticePermitDate DATE NULL;
GO
IF COL_LENGTH('core.Staff', 'SalaryTypeID') IS NULL
    ALTER TABLE core.Staff ADD SalaryTypeID TINYINT NOT NULL CONSTRAINT DF_Staff_SalaryType DEFAULT(1);
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Staff_StaffCategory')
    ALTER TABLE core.Staff ADD CONSTRAINT FK_Staff_StaffCategory FOREIGN KEY (StaffCategoryID) REFERENCES ref.StaffCategories(StaffCategoryID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Staff_ContractType')
    ALTER TABLE core.Staff ADD CONSTRAINT FK_Staff_ContractType FOREIGN KEY (ContractTypeID) REFERENCES ref.ContractTypes(ContractTypeID);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'FK_Staff_SalaryType')
    ALTER TABLE core.Staff ADD CONSTRAINT FK_Staff_SalaryType FOREIGN KEY (SalaryTypeID) REFERENCES ref.SalaryTypes(SalaryTypeID);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Staff_NationalNo_NotNull' AND object_id = OBJECT_ID(N'core.Staff'))
    CREATE UNIQUE INDEX UX_Staff_NationalNo_NotNull ON core.Staff(NationalNo) WHERE NationalNo IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Staff_Category_Active' AND object_id = OBJECT_ID(N'core.Staff'))
    CREATE INDEX IX_Staff_Category_Active ON core.Staff(StaffCategoryID, IsActive);
GO

IF EXISTS (
    SELECT 1
    FROM sys.columns
    WHERE object_id = OBJECT_ID(N'sec.Users')
      AND name = N'StaffID'
      AND is_nullable = 1
)
BEGIN
    IF EXISTS (SELECT 1 FROM sec.Users WHERE StaffID IS NULL)
    BEGIN
        RAISERROR(N'لا يمكن جعل StaffID إلزاميا لأن هناك مستخدمين غير مربوطين بموظفين.', 16, 1);
    END
    ELSE
    BEGIN
        ALTER TABLE sec.Users ALTER COLUMN StaffID INT NOT NULL;
    END
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Users_StaffID' AND object_id = OBJECT_ID(N'sec.Users'))
    CREATE UNIQUE INDEX UX_Users_StaffID ON sec.Users(StaffID);
GO

PRINT N'Migration 002 completed: staff profile and mandatory user-staff link.';
GO
