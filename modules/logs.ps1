Add-PodeRoute -Method Get -Path '/api/vms/:name/logs' -ScriptBlock {
    try {
        $lines = [int](Get-BodyValue $WebEvent.Query 'lines' 50)
        $data = Get-VMLogs -Name $WebEvent.Parameters['name'] -Lines $lines
        Write-Ok -Data @($data)
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}
