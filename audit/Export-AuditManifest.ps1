[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Server,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]{1,40}$')][string]$RunId,
    [Parameter(Mandatory)][ValidateSet('A', 'B')][string]$Config,
    [Parameter(Mandatory)][string]$AuditDirectory,
    [Parameter(Mandatory)][string]$OutputPath,
    [switch]$TrustServerCertificate
)

$ErrorActionPreference = 'Stop'
$Config = $Config.ToUpperInvariant()
if (-not [System.IO.Path]::IsPathRooted($AuditDirectory) -or $AuditDirectory -notmatch '^(?:[A-Za-z]:\\|\\\\)') {
    throw 'AuditDirectory must be an absolute Windows path on the SQL Server host.'
}
$directory = Get-Item -LiteralPath $AuditDirectory
if ($directory -isnot [System.IO.DirectoryInfo]) {
    throw 'AuditDirectory must be a directory.'
}
$manifestPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
$manifestParent = [System.IO.Path]::GetDirectoryName($manifestPath)
if (-not [System.IO.Directory]::Exists($manifestParent)) {
    throw 'Create the output directory before exporting a manifest.'
}
if (Test-Path -LiteralPath $manifestPath) {
    throw 'The output manifest already exists.'
}

$auditName = if ($Config -eq 'A') { 'Audit_Update' } else { 'Audit_SelectUpdate' }
$stopSql = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '03_disable_audit.sql')
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder
$builder['Data Source'] = $Server
$builder['Initial Catalog'] = 'SupermarketAuditDB'
$builder['Integrated Security'] = $true
$builder['Encrypt'] = $Server -notmatch '^\(localdb\)\\'
$builder['TrustServerCertificate'] = $TrustServerCertificate.IsPresent
$builder['Pooling'] = $false
$connection = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString

try {
    $connection.Open()
    $command = $connection.CreateCommand()
    $command.CommandText = "SELECT CONVERT(nvarchar(128), SERVERPROPERTY('ComputerNamePhysicalNetBIOS'));"
    if ($command.ExecuteScalar() -ne $env:COMPUTERNAME) {
        throw 'Run the manifest export directly on the SQL Server host.'
    }

    # Keep the same session lock through stop, SQL read-back and file measurements.
    $command.CommandText = @"
DECLARE @result int;
EXEC @result = sys.sp_getapplock
    @Resource = N'Seminar11.AuditAB', @LockMode = 'Exclusive',
    @LockOwner = 'Session', @LockTimeout = 10000, @DbPrincipal = 'public';
SELECT @result;
"@
    if ($command.ExecuteScalar() -lt 0) {
        throw 'Could not acquire the Audit A/B lock.'
    }

    $command.CommandText = @"
IF EXISTS (
    SELECT 1 FROM sys.server_audits
    WHERE name IN (N'Audit_Update', N'Audit_SelectUpdate') AND name <> @audit AND is_state_enabled = 1
)
   OR EXISTS (
       SELECT 1 FROM sys.database_audit_specifications
       WHERE name IN (N'Spec_Update_SanPham', N'Spec_SelectUpdate_SanPham')
         AND name <> CASE @audit WHEN N'Audit_Update' THEN N'Spec_Update_SanPham' ELSE N'Spec_SelectUpdate_SanPham' END
         AND is_state_enabled = 1
   )
    THROW 51020, 'The other Audit configuration is enabled.', 1;
SELECT audit_guid
FROM sys.server_file_audits
WHERE name = @audit AND log_file_path COLLATE Latin1_General_100_CI_AS = @directory;
"@
    $command.Parameters.Add('@audit', [System.Data.SqlDbType]::NVarChar, 128).Value = $auditName
    $command.Parameters.Add('@directory', [System.Data.SqlDbType]::NVarChar, 4000).Value = $directory.FullName.TrimEnd('\') + '\'
    $auditGuid = $command.ExecuteScalar()
    if ($auditGuid -isnot [guid]) {
        throw 'The selected Audit does not target the supplied directory.'
    }

    $command.Parameters.Clear()
    $command.CommandText = $stopSql
    [void]$command.ExecuteNonQuery()
    $command.CommandText = "SELECT CONVERT(varchar(27), SYSUTCDATETIME(), 126) + 'Z';"
    $closedAt = $command.ExecuteScalar()

    $files = @(Get-ChildItem -LiteralPath $directory.FullName -File -Force -Filter '*.sqlaudit' | Sort-Object Name)
    if ($files.Count -eq 0) {
        throw 'No audit files were found in the closed directory.'
    }
    $filePrefix = '{0}_{1}_' -f $auditName, $auditGuid
    $command.CommandText = @"
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM sys.fn_get_audit_file(@file, DEFAULT, DEFAULT)
    WHERE file_name COLLATE Latin1_General_100_CI_AS = @file
) THEN 1 ELSE 0 END;
"@
    $fileParameter = $command.Parameters.Add('@file', [System.Data.SqlDbType]::NVarChar, 260)
    $manifest = foreach ($file in $files) {
        if (-not $file.Name.StartsWith($filePrefix, [StringComparison]::OrdinalIgnoreCase) -or
            $file.Length -le 0 -or $file.FullName.Length -gt 260) {
            throw "Unexpected audit file in this run directory: $($file.Name)"
        }
        $fileParameter.Value = $file.FullName
        if ($command.ExecuteScalar() -ne 1) {
            throw "SQL Server could not verify a record in $($file.Name)."
        }
        $file.Refresh()
        [pscustomobject][ordered]@{
            run_id           = $RunId
            config           = $Config
            file_name        = $file.FullName
            bytes            = $file.Length
            finalized_at_utc = $closedAt
        }
    }

    $temporaryPath = Join-Path $manifestParent ('.audit-manifest-' + [guid]::NewGuid() + '.tmp')
    try {
        $csvLines = @($manifest | ConvertTo-Csv -NoTypeInformation)
        [System.IO.File]::WriteAllLines($temporaryPath, $csvLines, (New-Object System.Text.UTF8Encoding $false))
        [System.IO.File]::Move($temporaryPath, $manifestPath)
    } finally {
        if ([System.IO.File]::Exists($temporaryPath)) {
            [System.IO.File]::Delete($temporaryPath)
        }
    }
    Write-Output $manifestPath
} finally {
    $connection.Dispose()
}
