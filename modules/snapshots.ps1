Add-PodeRoute -Method Post -Path '/api/vms/:name/snapshots' -ScriptBlock {
    try {
        $name   = $WebEvent.Parameters['name']
        $snap   = $WebEvent.Data['name']
        $reason = [string]$WebEvent.Data['reason']
        if (-not $snap) {
            Write-PodeJsonResponse -StatusCode 400 -Value @{ ok = $false; error = "Nombre obligatorio" }
            return
        }
        New-VMSnapshot -Name $name -SnapName $snap `
            -Description ([string]$WebEvent.Data['description']) `
            -Memory ([bool]$WebEvent.Data['memory']) `
            -Quiesce ([bool]$WebEvent.Data['quiesce']) `
            -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "Snapshot '$snap' creado" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Delete -Path '/api/vms/:name/snapshots/:snap' -ScriptBlock {
    try {
        $reason = [string]$WebEvent.Data['reason']
        Remove-VMSnapshot -Name $WebEvent.Parameters['name'] -SnapName $WebEvent.Parameters['snap'] -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "Snapshot eliminado" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Post -Path '/api/vms/:name/snapshots/:snap/restore' -ScriptBlock {
    try {
        $reason = [string]$WebEvent.Data['reason']
        Restore-VMSnapshot -Name $WebEvent.Parameters['name'] -SnapName $WebEvent.Parameters['snap'] -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "VM restaurada al snapshot" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}