Add-PodeRoute -Method Get -Path '/api/audit' -ScriptBlock {
    try {
        $date  = $WebEvent.Query['date']
        if (-not $date) { $date = (Get-Date).ToString('yyyy-MM-dd') }
        $vm    = $WebEvent.Query['vm']
        $limit = 200
        if ($WebEvent.Query['limit']) { $limit = [int]$WebEvent.Query['limit'] }

        $data = Get-AuditLog -Date $date -Vm $vm -Limit $limit
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @($data) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}