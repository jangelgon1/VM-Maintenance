Add-PodeRoute -Method Post -Path '/api/vms/:name/power' -ScriptBlock {
    try {
        $name   = $WebEvent.Parameters['name']
        $action = Get-BodyValue $WebEvent.Data 'action'
        if (-not $action) { Write-ErrorResponse "Falta 'action'" 400; return }
        Invoke-PowerAction -Name $name -Action $action
        Write-Ok -Message "VM $name : $action ejecutado"
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}
