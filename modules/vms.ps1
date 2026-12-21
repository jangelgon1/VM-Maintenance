Add-PodeRoute -Method Get -Path '/api/mode' -ScriptBlock {
    $c = Get-VMConfig
    Write-PodeJsonResponse -StatusCode 200 -Value @{
        ok   = $true
        data = @{ demo = [bool]$c.DEMO_MODE }
    }
}

Add-PodeRoute -Method Get -Path '/api/vms' -ScriptBlock {
    try {
        $vms = Get-VMList
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @($vms) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Get -Path '/api/vms/:name' -ScriptBlock {
    try {
        $detail = Get-VMDetail -Name $WebEvent.Parameters['name']
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = $detail }
    } catch {
        Write-PodeJsonResponse -StatusCode 404 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Patch -Path '/api/vms/:name/notes' -ScriptBlock {
    try {
        $name   = $WebEvent.Parameters['name']
        $notes  = [string]$WebEvent.Data['notes']
        $reason = [string]$WebEvent.Data['reason']
        Set-VMNotes -Name $name -Notes $notes -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "Notas actualizadas" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}