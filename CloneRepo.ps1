if(-not [bool]$global:GLOBALS_IMPORTED) {
    . C:\dev\github\ps-dev-helpers\_Globals.ps1
}

if (-not [bool]$global:DEVOPS_PAT) {
    $msg = @'
$global:DEVOPS_PAT is not set. 

1. Open your Powershell profile in VS Code with command: code $profile
2. Add this line: $global:DEVOPS_PAT = '...'
3. Restart Powershell

Profile location:
{0}
'@ -f $profile
    
    # [System.Windows.Forms.MessageBox]::Show($msg, 'Missing Azure DevOps PAT',
    # [System.Windows.Forms.MessageBoxButtons]::OK,
    #     [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    Write-Error $msg -ErrorAction Stop
}

function CloneRepo {

	Import-Module PSMenu -ErrorAction Stop

	# CloneRepo
    # v0.2 - 2026-03-23
	# This script helps you to clone one of the commonly used repos, create a branch for your issue and open it in VS Code.
	
	$Token = $global:DEVOPS_PAT
	$base64 = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes(":$Token"))
    $Headers = @{
        Authorization  = "Basic $base64"
        "Content-Type" = "application/json"
    }
	$url = 'https://dev.azure.com/4psnl/4e4c1481-984c-4784-8eb9-988c831c195b/_apis/git/repositories?api-version=7.1'

	$repoData = Invoke-RestMethod -Method Get -Uri $url -Headers $Headers
	
	$repos = $repoData.value | Where-Object { $_.name.StartsWith("4PS") }

	if(-not $repos) {
		Write-Host "No repositories found or failed to fetch repositories." -ForegroundColor Red
		return
	}

	if(-not ([bool]$global:DEV_ROOT)) {
        Write-Host "DEV_ROOT environment variable not set." -ForegroundColor Red
        Write-Host "1. Run command 'code `$profile'" -ForegroundColor Yellow
        Write-Host "2. Add this line to the top of the file:" -ForegroundColor Yellow
        Write-Host "    `$global:DEV_ROOT = 'C:\dev\...';" -ForegroundColor Green
        Write-Host "3. Replace the path with the full path to the root directory of your AL projects" -ForegroundColor Yellow
        Write-Host "4. Restart Powershell/Terminal" -ForegroundColor Yellow

        return
    }

	$TicketNo = Read-Host -Prompt 'Enter FBE- Ticket number'
	if(-not $TicketNo) {
		Write-Host "No issue number provided. Aborting." -ForegroundColor Red
		return
	}

	if($TicketNo -eq 'here') {
		$TargetDir = '.'
	} else {
		Set-Location $global:DEV_ROOT

		if(-not $TicketNo.StartsWith('FBE-')) {
			if($TicketNo.StartsWith('hotfix')) {
				$TargetDir = $TicketNo.Replace('/', '-')
			} else {
				$TargetDir = "FBE-${TicketNo}"
			}
		}
	}

	$repos = $repos | Sort-Object -Property name 
	$repoSelection = @()
	$repoMenu = @()

	foreach($repo in $repos) {
		if($repo.isDisabled -or $repo.isInMaintenance) {
			continue
		}
		$repoMenu += $repo.name
		$repoSelection += [PSCustomObject]@{
			name = $repo.name
			remoteUrl = $repo.remoteUrl
		}
	}

	Write-Host "Select a repository to clone:" -ForegroundColor Cyan
	$selectedRepo = Show-Menu $repoMenu

	$selected = @{
		name=$selectedRepo;
		url=($repoSelection | Where-Object { $_.name -eq $selectedRepo }).remoteUrl
	}

	if(-not $selected) {
		Write-Host "No repository selected. Aborting." -ForegroundColor Red
		return
	}

	if(-not (Test-Path $TargetDir )) {
		New-Item -ItemType Directory -Path $TargetDir  | Out-Null
		Write-Host "Created directory: $TargetDir" -ForegroundColor Green
	}

	Set-Location $TargetDir

	git clone $selected.url ("{0}" -f $selected.name) --quiet
	$repoDir = "./"+("{0}" -f $selected.name)

	Set-Location $repoDir

	if($TicketNo -eq 'here') {
		$TicketNo = Read-Host -Prompt 'Enter ticket no. to create a branch (4 digits)'
	}

	if([bool]$TicketNo) {

		$targetBranchName = "feature/FBE-${TicketNo}"
		if($TicketNo.StartsWith('hotfix')) {
			$targetBranchName = $TicketNo
		}

		if(-not ([bool](git branch --list "master"))) {
			Write-Host "Master branch not found.."
			return
		}

		if([bool](git branch --list -r "origin/$targetBranchName")) {
			git checkout $targetBranchName
		} else {
			if((Read-Host -Prompt "Create branch '${targetBranchName}'? (y/n)") -eq 'y') {
				git checkout -b $targetBranchName master
			}
		}
	}

	$appDir = (Get-ChildItem -Recurse -Directory -Filter "app").FullName

	if([bool]$appDir) {
		code $appDir
	} else {
		Invoke-Expression "explorer.exe ."
	}
}

Set-Alias cr CloneRepo