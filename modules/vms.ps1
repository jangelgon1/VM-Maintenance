Add-PodeRoute -Method Get -Path '/api/vms' -ScriptBlock {
    try { Write-Ok -Data @(Get-VMList) }
    catch { Write-ErrorResponse $_.Exception.Message 500 }
}

Add-PodeRoute -Method Get -Path '/api/vms/:name' -ScriptBlock {
    try {
        $d = Get-VMDetail -Name $WebEvent.Parameters['name']
        Write-Ok -Data $d
    } catch { Write-ErrorResponse $_.Exception.Message 404 }
}

Add-PodeRoute -Method Get -Path '/api/mode' -ScriptBlock {
    Write-Ok -Data @{ demo = (Use-Demo) }
}
