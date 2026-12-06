using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public sealed record LabTestInput(
    string? TestCode, string? TestNameAr, string? TestNameEn, int LabTestCategoryId, int? UnitId,
    bool IsNumeric, decimal? NormalLow, decimal? NormalHigh, decimal? CriticalLow, decimal? CriticalHigh,
    string? ResultOptionsText, decimal? UnitCost, int? SortOrder, bool IsActive, bool AllowAttachments);

public sealed record LabComponentInput(
    string? ComponentNameAr, int? UnitId, decimal? NormalLow, decimal? NormalHigh, decimal? CriticalLow, decimal? CriticalHigh,
    string? OptionsText, bool IsRequired, bool IsActive);

public sealed record LabCategoryInput(string? CategoryCode, string? CategoryNameAr, string? CategoryNameEn);

/// <summary>
/// The lab test catalog (ref.LabTests and the components of composite tests): the tests the center offers,
/// their units, normal ranges and critical limits. Not patients' orders. Changing a range affects results
/// entered from now on; every change is written to the audit log with the old and new values.
/// </summary>
public static class LabCatalogEndpoints
{
    public static IEndpointRouteBuilder MapLabCatalogEndpoints(this IEndpointRouteBuilder app)
    {
        var group = app.MapGroup("/api/lab/catalog").RequireAuthorization().WithTags("Lab catalog");
        group.MapGet("", GetTestsAsync);
        group.MapGet("/lookups", GetLookupsAsync);
        group.MapGet("/{id:int}/components", GetComponentsAsync);
        group.MapPost("", CreateTestAsync);
        group.MapPut("/{id:int}", UpdateTestAsync);
        group.MapPut("/components/{componentId:int}", UpdateComponentAsync);
        group.MapPost("/categories", CreateCategoryAsync);
        return app;
    }

    private static bool CanView(HttpContext ctx) => ctx.User.HasPermission("LAB.VIEW") || ctx.User.HasPermission("LAB.MANAGE");
    private static bool CanManage(HttpContext ctx) => ctx.User.HasPermission("LAB.MANAGE");

    private static async Task<IResult> GetTestsAsync(HttpContext ctx, Db db)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await ReadAsync(Command(conn, null, @"
SELECT t.LabTestID, t.TestCode, t.TestNameAr, t.TestNameEn, t.LabTestCategoryID, c.CategoryNameAr, t.UnitID, u.UnitNameAr, u.UnitCode,
       t.IsNumeric, t.IsComposite, t.NormalLow, t.NormalHigh, t.CriticalLow, t.CriticalHigh, t.ResultOptionsText, t.UnitCost,
       t.SortOrder, t.IsActive, t.AllowAttachments,
       (SELECT COUNT(*) FROM ref.LabTestComponents x WHERE x.ParentLabTestID = t.LabTestID AND x.IsActive = 1) AS ComponentsCount,
       (SELECT COUNT(*) FROM ref.LabTestComponents x WHERE x.ParentLabTestID = t.LabTestID AND x.IsActive = 1 AND x.DataType = N'NUMERIC'
           AND x.NormalLow IS NULL AND x.NormalHigh IS NULL) AS ComponentsMissingRange,
       (SELECT COUNT(*) FROM lab.LabOrderTests ot WHERE ot.LabTestID = t.LabTestID) AS TimesOrdered,
       CAST(CASE WHEN t.IsNumeric = 1 AND t.IsComposite = 0 AND t.NormalLow IS NULL AND t.NormalHigh IS NULL THEN 1 ELSE 0 END AS BIT) AS MissingRange
FROM ref.LabTests t
INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = t.LabTestCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = t.UnitID
ORDER BY c.SortOrder, c.CategoryNameAr, t.SortOrder, t.TestNameAr;"));
        if (!CanManage(ctx) && !ctx.User.HasPermission("LAB.RESULTS")) foreach (var r in rows) r.Remove("unitCost");
        return Results.Ok(new { success = true, data = rows });
    }

    private static async Task<IResult> GetLookupsAsync(HttpContext ctx, Db db)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var categories = await ReadAsync(Command(conn, null, "SELECT LabTestCategoryID AS Id, CategoryNameAr AS Name, CategoryCode AS Code FROM ref.LabTestCategories WHERE IsActive = 1 ORDER BY SortOrder, CategoryNameAr"));
        var units = await ReadAsync(Command(conn, null, "SELECT UnitID AS Id, UnitNameAr + CASE WHEN UnitCode IS NULL THEN N'' ELSE N' (' + UnitCode + N')' END AS Name FROM ref.UnitsOfMeasure ORDER BY UnitNameAr"));
        return Results.Ok(new { success = true, data = new { categories, units } });
    }

    private static async Task<IResult> GetComponentsAsync(HttpContext ctx, Db db, int id)
    {
        if (!CanView(ctx)) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var rows = await ReadAsync(Command(conn, null, @"
SELECT c.LabTestComponentID, c.ComponentCode, c.ComponentNameAr, c.DataType, c.UnitID, u.UnitNameAr, c.NormalLow, c.NormalHigh,
       c.CriticalLow, c.CriticalHigh, c.OptionsText, c.SortOrder, c.IsRequired, c.IsActive
FROM ref.LabTestComponents c
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = c.UnitID
WHERE c.ParentLabTestID = @ID
ORDER BY c.SortOrder, c.LabTestComponentID;", ("@ID", id)));
        return Results.Ok(new { success = true, data = rows });
    }

    private static List<string> ValidateRanges(decimal? low, decimal? high, decimal? critLow, decimal? critHigh)
    {
        var errors = new List<string>();
        if (low.HasValue && high.HasValue && low > high) errors.Add("الحد الأدنى الطبيعي أكبر من الحد الأعلى.");
        if (critLow.HasValue && low.HasValue && critLow > low) errors.Add("الحد الحرج الأدنى يجب أن يكون أقل من الحد الطبيعي الأدنى أو مساويا له.");
        if (critHigh.HasValue && high.HasValue && critHigh < high) errors.Add("الحد الحرج الأعلى يجب أن يكون أكبر من الحد الطبيعي الأعلى أو مساويا له.");
        if (critLow.HasValue && critHigh.HasValue && critLow >= critHigh) errors.Add("الحد الحرج الأدنى يجب أن يكون أقل من الحد الحرج الأعلى.");
        return errors;
    }

    private static List<string> ValidateTest(LabTestInput input, bool creating)
    {
        var errors = new List<string>();
        if (creating && string.IsNullOrWhiteSpace(input.TestCode)) errors.Add("اكتب رمز التحليل.");
        if (string.IsNullOrWhiteSpace(input.TestNameAr)) errors.Add("اكتب اسم التحليل بالعربية.");
        if (input.LabTestCategoryId <= 0) errors.Add("اختر فئة التحليل.");
        if (input.UnitCost is < 0) errors.Add("التكلفة لا تكون سالبة.");
        if (input.IsNumeric) errors.AddRange(ValidateRanges(input.NormalLow, input.NormalHigh, input.CriticalLow, input.CriticalHigh));
        return errors;
    }

    private static async Task<IResult> CreateTestAsync(HttpContext ctx, Db db, LabTestInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        var errors = ValidateTest(input, creating: true);
        if (errors.Count > 0) return Bad(string.Join(Environment.NewLine, errors));
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var code = input.TestCode!.Trim().ToUpperInvariant();
            if (await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM ref.LabTests WITH (UPDLOCK, HOLDLOCK) WHERE TestCode=@C", ("@C", code)) > 0)
                return Bad($"الرمز {code} مستخدم لتحليل آخر.");
            var id = await ScalarAsync(conn, tx, @"
INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, UnitID, NormalLow, NormalHigh, CriticalLow, CriticalHigh,
                          IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments, UnitCost, ResultOptionsText)
OUTPUT INSERTED.LabTestID
VALUES (@Cat, @Code, @Ar, @En, @Unit, @NL, @NH, @CL, @CH, @Num, ISNULL(@Sort, (SELECT ISNULL(MAX(SortOrder), 0) + 10 FROM ref.LabTests)), @Active, 0, @Att, @Cost, @Opt);",
                Params(input, code));
            await AuditWriter.WriteAsync(conn, ctx, "LAB_TEST_CREATE", "ref.LabTests", id.ToString(), null, Describe(input, code), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = $"تمت إضافة التحليل {input.TestNameAr!.Trim()}.", data = new { labTestId = id } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> UpdateTestAsync(HttpContext ctx, Db db, int id, LabTestInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        var errors = ValidateTest(input, creating: false);
        if (errors.Count > 0) return Bad(string.Join(Environment.NewLine, errors));
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var old = (await ReadAsync(Command(conn, tx, "SELECT TestCode, TestNameAr, UnitID, NormalLow, NormalHigh, CriticalLow, CriticalHigh, IsNumeric, IsActive, UnitCost FROM ref.LabTests WITH (UPDLOCK) WHERE LabTestID=@ID", ("@ID", id)))).FirstOrDefault();
            if (old is null) return Results.NotFound(new { success = false, message = "التحليل غير موجود" });
            var code = Convert.ToString(old["testCode"])!;
            await using (var cmd = Command(conn, tx, @"
UPDATE ref.LabTests SET LabTestCategoryID=@Cat, TestNameAr=@Ar, TestNameEn=@En, UnitID=@Unit, NormalLow=@NL, NormalHigh=@NH,
       CriticalLow=@CL, CriticalHigh=@CH, IsNumeric=@Num, SortOrder=ISNULL(@Sort, SortOrder), IsActive=@Active, AllowAttachments=@Att,
       UnitCost=@Cost, ResultOptionsText=@Opt
WHERE LabTestID=@ID;", Params(input, code).Append(("@ID", (object?)id)).ToArray()))
                await cmd.ExecuteNonQueryAsync();
            var before = $"{old["testNameAr"]} unit={old["unitID"]} normal={old["normalLow"]}-{old["normalHigh"]} critical={old["criticalLow"]}-{old["criticalHigh"]} numeric={old["isNumeric"]} active={old["isActive"]} cost={old["unitCost"]}";
            await AuditWriter.WriteAsync(conn, ctx, "LAB_TEST_UPDATE", "ref.LabTests", id.ToString(), before, Describe(input, code), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ التحليل. الحدود الجديدة تطبق على النتائج المدخلة من الآن." });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> UpdateComponentAsync(HttpContext ctx, Db db, int componentId, LabComponentInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        var errors = new List<string>();
        if (string.IsNullOrWhiteSpace(input.ComponentNameAr)) errors.Add("اكتب اسم المكون.");
        errors.AddRange(ValidateRanges(input.NormalLow, input.NormalHigh, input.CriticalLow, input.CriticalHigh));
        if (errors.Count > 0) return Bad(string.Join(Environment.NewLine, errors));
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var old = (await ReadAsync(Command(conn, tx, "SELECT ComponentNameAr, NormalLow, NormalHigh, CriticalLow, CriticalHigh, IsActive FROM ref.LabTestComponents WITH (UPDLOCK) WHERE LabTestComponentID=@ID", ("@ID", componentId)))).FirstOrDefault();
            if (old is null) return Results.NotFound(new { success = false, message = "المكون غير موجود" });
            await using (var cmd = Command(conn, tx, @"
UPDATE ref.LabTestComponents SET ComponentNameAr=@Ar, UnitID=@Unit, NormalLow=@NL, NormalHigh=@NH, CriticalLow=@CL, CriticalHigh=@CH,
       OptionsText=@Opt, IsRequired=@Req, IsActive=@Active
WHERE LabTestComponentID=@ID;",
                ("@Ar", input.ComponentNameAr!.Trim()), ("@Unit", input.UnitId), ("@NL", input.NormalLow), ("@NH", input.NormalHigh),
                ("@CL", input.CriticalLow), ("@CH", input.CriticalHigh), ("@Opt", Clean(input.OptionsText)), ("@Req", input.IsRequired),
                ("@Active", input.IsActive), ("@ID", componentId)))
                await cmd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "LAB_COMPONENT_UPDATE", "ref.LabTestComponents", componentId.ToString(),
                $"{old["componentNameAr"]} normal={old["normalLow"]}-{old["normalHigh"]} critical={old["criticalLow"]}-{old["criticalHigh"]} active={old["isActive"]}",
                $"{input.ComponentNameAr!.Trim()} normal={input.NormalLow}-{input.NormalHigh} critical={input.CriticalLow}-{input.CriticalHigh} active={input.IsActive}", tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ المكون." });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static async Task<IResult> CreateCategoryAsync(HttpContext ctx, Db db, LabCategoryInput input)
    {
        if (!CanManage(ctx)) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.CategoryNameAr)) return Bad("اكتب اسم الفئة.");
        var code = string.IsNullOrWhiteSpace(input.CategoryCode) ? "CAT_" + DateTime.Now.ToString("yyMMddHHmmss") : input.CategoryCode.Trim().ToUpperInvariant();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            if (await ScalarAsync(conn, tx, "SELECT COUNT(*) FROM ref.LabTestCategories WITH (UPDLOCK, HOLDLOCK) WHERE CategoryCode=@C OR CategoryNameAr=@N", ("@C", code), ("@N", input.CategoryNameAr.Trim())) > 0)
                return Bad("توجد فئة بنفس الاسم أو الرمز.");
            var id = await ScalarAsync(conn, tx, @"
INSERT INTO ref.LabTestCategories (CategoryCode, CategoryNameAr, CategoryNameEn, SortOrder, IsActive)
OUTPUT INSERTED.LabTestCategoryID
VALUES (@C, @N, @E, (SELECT ISNULL(MAX(SortOrder), 0) + 10 FROM ref.LabTestCategories), 1);",
                ("@C", code), ("@N", input.CategoryNameAr.Trim()), ("@E", Clean(input.CategoryNameEn)));
            await AuditWriter.WriteAsync(conn, ctx, "LAB_CATEGORY_CREATE", "ref.LabTestCategories", id.ToString(), null, input.CategoryNameAr.Trim(), tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تمت إضافة الفئة.", data = new { labTestCategoryId = id } });
        }
        catch { try { await tx.RollbackAsync(); } catch { } throw; }
    }

    private static (string, object?)[] Params(LabTestInput input, string code) =>
    [
        ("@Cat", input.LabTestCategoryId), ("@Code", code), ("@Ar", input.TestNameAr!.Trim()), ("@En", Clean(input.TestNameEn)), ("@Unit", input.UnitId),
        // A non-numeric test keeps no numeric ranges, so the result screen never flags text by mistake.
        ("@NL", input.IsNumeric ? input.NormalLow : null), ("@NH", input.IsNumeric ? input.NormalHigh : null),
        ("@CL", input.IsNumeric ? input.CriticalLow : null), ("@CH", input.IsNumeric ? input.CriticalHigh : null),
        ("@Num", input.IsNumeric), ("@Sort", input.SortOrder), ("@Active", input.IsActive), ("@Att", input.AllowAttachments),
        ("@Cost", input.UnitCost), ("@Opt", Clean(input.ResultOptionsText)),
    ];

    private static string Describe(LabTestInput i, string code) =>
        $"{code} {i.TestNameAr?.Trim()} unit={i.UnitId} normal={i.NormalLow}-{i.NormalHigh} critical={i.CriticalLow}-{i.CriticalHigh} numeric={i.IsNumeric} active={i.IsActive} cost={i.UnitCost}";

    private static IResult Bad(string message) => Results.BadRequest(new { success = false, message });
    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    private static SqlCommand Command(SqlConnection conn, SqlTransaction? tx, string sql, params (string Name, object? Value)[] args)
    {
        var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        foreach (var (name, value) in args) cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        return cmd;
    }

    private static async Task<int> ScalarAsync(SqlConnection conn, SqlTransaction tx, string sql, params (string Name, object? Value)[] args)
    {
        await using var cmd = Command(conn, tx, sql, args);
        return Convert.ToInt32(await cmd.ExecuteScalarAsync());
    }

    private static async Task<List<Dictionary<string, object?>>> ReadAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using (cmd)
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
                for (var i = 0; i < reader.FieldCount; i++)
                {
                    var name = reader.GetName(i);
                    row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
                }
                result.Add(row);
            }
        }
        return result;
    }
}
