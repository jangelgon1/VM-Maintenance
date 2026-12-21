Add-PodeRoute -Method Post -Path '/api/session' -ScriptBlock {
    try {
        $user    = [string]$WebEvent.Data['user']
        $pass    = [string]$WebEvent.Data['password']
        $vcenter = [string]$WebEvent.Data['vcenter']
        if (-not $user -or -not $pass -or -not $vcenter) {
            Write-PodeJsonResponse -StatusCode 400 -Value @{ ok = $false; error = "Faltan user, password o vcenter" }
            return
        }
        $session = New-VMSession -User $user -Password $pass -VCenter $vcenter
        Set-PodeCookie -Name 'vmmaint_sid' -Value $session.SessionId -HttpOnly
        Write-PodeJsonResponse -StatusCode 200 -Value @{
            ok      = $true
            user    = $session.User
            vcenter = $session.VCenter
            demo    = [bool](Get-VMConfig).DEMO_MODE
        }
    } catch {
        Write-PodeJsonResponse -StatusCode 401 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Post -Path '/api/session/logout' -ScriptBlock {
    try {
        $sid = $WebEvent.Cookies['vmmaint_sid'].Value
        Remove-VMSession -SessionId $sid
        Set-PodeCookie -Name 'vmmaint_sid' -Value '' -ExpiryDate ([DateTime]::Now.AddYears(-1))
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Get -Path '/api/session' -ScriptBlock {
    try {
        $sid = $WebEvent.Cookies['vmmaint_sid'].Value
        $s = Get-VMSession -SessionId $sid
        if (-not $s) {
            Write-PodeJsonResponse -StatusCode 401 -Value @{ ok = $false; error = "No autenticado" }
            return
        }
        Write-PodeJsonResponse -StatusCode 200 -Value @{
            ok      = $true
            user    = $s.User
            vcenter = $s.VCenter
        }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Get -Path '/api/vcenters' -ScriptBlock {
    try {
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @(Get-KnownVCenters) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}

Add-PodeRoute -Method Post -Path '/api/vcenters' -ScriptBlock {
    try {
        $server = [string]$WebEvent.Data['vcenter']
        if (-not $server) {
            Write-PodeJsonResponse -StatusCode 400 -Value @{ ok = $false; error = "Falta 'vcenter'" }
            return
        }
        Add-KnownVCenter -Server $server
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @(Get-KnownVCenters) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}