function Write-Json {
    param($Data, [int]$Status = 200)
    Write-PodeJsonResponse -Value $Data -StatusCode $Status
}

function Write-Ok {
    param($Data = $null, [string]$Message = $null)
    $payload = @{ ok = $true }
    if ($null -ne $Data)    { $payload.data    = $Data }
    if ($null -ne $Message) { $payload.message = $Message }
    Write-Json $payload 200
}

function Write-ErrorResponse {
    param([string]$Message, [int]$Status = 500)
    Write-Json @{ ok = $false; error = $Message } $Status
}

function Get-BodyValue {
    param($Body, [string]$Key, $Default = $null)
    if ($null -eq $Body) { return $Default }
    if ($Body -is [hashtable] -and $Body.ContainsKey($Key)) { return $Body[$Key] }
    if ($Body.PSObject.Properties.Name -contains $Key)       { return $Body.$Key }
    return $Default
}
