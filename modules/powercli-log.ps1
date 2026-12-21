Add-PodeRoute -Method Get -Path '/api/powercli-log' -ScriptBlock {
    try {
        if (-not (Test-PowerCliLogEnabled)) {
            Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; enabled = $false; data = @() }
            return
        }
        $limit = 100
        if ($WebEvent.Query['limit']) { $limit = [int]$WebEvent.Query['limit'] }
        $data = Get-PowerCliLog -Limit $limit
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; enabled = $true; data = @($data) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Delete -Path '/api/powercli-log' -ScriptBlock {
    try {
        Clear-PowerCliLog
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "Log limpiado" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}