function GetPatFromCredentialManager {
	if(-not ([bool](Get-Module -ListAvailable -Name 'CredentialManager'))) {
        Write-Host 'Credential Manager module not found. Installing it now..' -ForegroundColor Yellow
        Install-Module -Name 'CredentialManager' -Force
    }
	Import-Module -Name CredentialManager

    if(-not [bool](Get-StoredCredential -Target jira)) {
        Write-Error 'No Jira PAT found in CredentialManager. Please set it first.'
		Write-Host "You can generate a PAT in Jira by going to User Settings > Personal Access Tokens > New Token." -ForegroundColor Yellow
		Write-Host "In Windows, go to Credential Manager > Windows Credentials > Add a generic credential" -ForegroundColor Yellow
		Write-Host "Set the 'Internet or network address' to 'jira', username can be anything (e.g. 'pat') and the password should be your Jira PAT." -ForegroundColor Yellow
		return
    }

    $patEncoded = (Get-StoredCredential -Target jira).Password;
    $ctmu = [System.Runtime.InteropServices.Marshal]::SecureStringToCoTaskMemUnicode($patEncoded);
    $pat = [System.Runtime.InteropServices.Marshal]::PtrToStringUni($ctmu);
    [System.Runtime.InteropServices.Marshal]::ZeroFreeCoTaskMemUnicode($ctmu);

    if(-not [bool]$pat) {
        Write-Error 'No Jira PAT found in CredentialManager. Please set it first.'
		return
    }  
	
	return $pat
}

function CreateJiraIssue {

    # CreateJiraIssue
    # v0.1 - 2026-08-07
	# This script enables you to create a Jira issue and automatically assign it to yourself. It also opens the newly created issue in the browser.

    if(-not ([bool]$global:MY_JIRA_EMAIL)) {
        Write-Host "MY_JIRA_EMAIL environment variable not set." -ForegroundColor Red
        Write-Host "1. Run command 'code `$profile'" -ForegroundColor Yellow
        Write-Host "2. Add this line to the top of the file:" -ForegroundColor Yellow
        Write-Host "    `$global:MY_JIRA_EMAIL = 'your-email@example.com';" -ForegroundColor Green
        Write-Host "3. Replace the email with your actual email address" -ForegroundColor Yellow
        Write-Host "4. Restart Powershell/Terminal" -ForegroundColor Yellow
        return
    }

    if(-not ([bool]$global:MY_JIRA_ID)) {
        Write-Host "MY_JIRA_ID environment variable not set. (You can find this ID in the URL when filtering the Backlog on tickets assigned to you)" -ForegroundColor Red
        Write-Host "1. Run command 'code `$profile'" -ForegroundColor Yellow
        Write-Host "2. Add this line to the top of the file:" -ForegroundColor Yellow
        Write-Host "    `$global:MY_JIRA_ID = '<your-jira-id>';" -ForegroundColor Green
        Write-Host "4. Restart Powershell/Terminal" -ForegroundColor Yellow
        return
    }

    $pat = GetPatFromCredentialManager

    $summary = Read-Host -Prompt 'Enter issue summary'

    $body = @{
        fields=@{
            summary=$summary
            assignee=@{id=$global:MY_JIRA_ID}
            issuetype=@{name='Task'}
            project=@{id='10063'}
            customfield_10333=@{id="10860"} #10860 = NL
            customfield_10095=@{id="10309"} # 10308=DP, 10309=SupportCall
        }
    } | ConvertTo-Json -Depth 10 -Compress


    $Headers = @{Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("eklop@4ps.nl:$($pat)")) }
    $res = Invoke-RestMethod -Method Post -Uri 'https://4ps.atlassian.net/rest/api/3/issue' -Headers $Headers -Body $body -ContentType 'application/json'
    
    Write-Host $res -ForegroundColor Cyan
    Read-Host -Prompt "Press Enter to open the issue in your browser, or Ctrl + C to cancel."
    Start-Process "https://4ps.atlassian.net/browse/$($res.key)"
}
Set-Alias createissue CreateJiraIssue