param(
    [string]$ApiBaseUrl = 'http://localhost:5080',
    [string]$PortalBaseUrl = ''
)

# API ayakta olmali; -PortalBaseUrl verilirse etkinlik formundaki konum secimi de denenir.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
[xml]$project = Get-Content -LiteralPath (Join-Path $repoRoot 'backend/AnkuApp.Api/AnkuApp.Api.csproj') -Raw
$settings = Get-Content -LiteralPath (Join-Path $env:APPDATA "Microsoft/UserSecrets/$($project.Project.PropertyGroup.UserSecretsId)/secrets.json") -Raw | ConvertFrom-Json
$script:passed = 0
Add-Type -AssemblyName System.Net.Http
$http = [System.Net.Http.HttpClient]::new()
$http.Timeout = [TimeSpan]::FromSeconds(40)

function Secret([string]$Key) {
    $value = $settings.$Key
    if (-not $value) { $value = $settings; foreach ($part in $Key.Split(':')) { $value = $value.$part } }
    if (-not $value) { throw "Eksik yerel ayar: $Key" }
    return [string]$value
}
function Check([bool]$Condition, [string]$Label) {
    if (-not $Condition) { throw "KONTROL BASARISIZ: $Label" }
    $script:passed++
    Write-Host "[OK] $Label"
}
function Api([string]$Method, [string]$Path, [string]$Token = '', $Payload = $null, [int]$Expected = 200, [string]$Base = $ApiBaseUrl) {
    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::new($Method), $Base.TrimEnd('/') + $Path)
    try {
        if ($Token) { $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token) }
        if ($null -ne $Payload) { $request.Content = [System.Net.Http.StringContent]::new(($Payload | ConvertTo-Json -Depth 8), [Text.Encoding]::UTF8, 'application/json') }
        $response = $http.SendAsync($request).GetAwaiter().GetResult()
        try {
            $content = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
            if ([int]$response.StatusCode -ne $Expected) { throw "$Method $Path : beklenen $Expected, gelen $([int]$response.StatusCode). $content" }
            if ($content) { return ($content | ConvertFrom-Json) }
        } finally { $response.Dispose() }
    } finally { $request.Dispose() }
}
function Portal([string]$Path, $Session, $Body = $null) {
    $request = @{ Uri = $PortalBaseUrl.TrimEnd('/') + $Path; UseBasicParsing = $true; WebSession = $Session; TimeoutSec = 30 }
    if ($null -ne $Body) { $request.Method = 'Post'; $request.Body = $Body }
    return (Invoke-WebRequest @request).Content
}
function FormToken([string]$Html) {
    return [Net.WebUtility]::HtmlDecode([regex]::Match($Html, 'name="__RequestVerificationToken"[^>]*value="([^"]+)"').Groups[1].Value)
}

$path = '/api/campus-locations'
$locationId = $null; $clubId = $null; $eventIds = @()
try {
    $admin = (Api POST '/api/auth/login' -Payload @{email='admin@ankuapp.test';password=(Secret 'Seed:AdminPassword')}).accessToken
    $student = (Api POST '/api/auth/login' -Payload @{email='ogrenci@ankuapp.test';password=(Secret 'Seed:StudentPassword')}).accessToken
    $manager = (Api POST '/api/auth/login' -Payload @{email='kulup@ankuapp.test';password=(Secret 'Seed:ClubPassword')}).accessToken

    Api GET $path -Expected 401 | Out-Null
    Api GET "$path/1" -Expected 401 | Out-Null
    Check $true 'Konum okumasinda JWT gerekli'

    $all = Api GET $path $student
    $seeded = @($all.items | Where-Object { $_.sourceUrl -like 'https://www.openstreetmap.org/*' })
    Check ($all.totalCount -eq $all.items.Count -and $seeded.Count -ge 20) 'Tandogan konumlari migration ile gelir'
    Check (@($seeded | Where-Object { -not $_.latitude -or -not $_.longitude -or -not $_.type }).Count -eq 0) 'Hazir konumlarin koordinati ve turu vardir'
    foreach ($search in @('eczacilik', 'ECZACILIK', 'Eczac%C4%B1l%C4%B1k')) {
        $found = Api GET "${path}?search=$search" $student
        Check ($found.totalCount -eq 1 -and $found.items[0].type -eq 'Academic') "Arama Turkce harf ve buyukluk farkini yok sayar: $search"
    }
    $byDescription = Api GET "${path}?search=astronomi" $student
    Check ($byDescription.totalCount -ge 1) 'Arama bina aciklamasindaki bolumleri de bulur'
    $library = Api GET "${path}?type=Library" $student
    Check ($library.totalCount -ge 1 -and @($library.items | Where-Object { $_.type -ne 'Library' }).Count -eq 0) 'Tur filtresi'
    $empty = Api GET "${path}?search=yokboylebiryer" $student
    Check ($empty.totalCount -eq 0 -and $empty.items.Count -eq 0 -and $empty.message) 'Sonucsuz arama acik bos durum doner'
    Api GET "${path}?type=Bina" $student -Expected 400 | Out-Null
    Api GET "${path}?search=$('a' * 101)" $student -Expected 400 | Out-Null
    Check $true 'Gecersiz tur ve cok uzun arama reddedilir'
    Api GET "$path/2147483647" $student -Expected 404 | Out-Null
    Check $true 'Olmayan konum 404 doner'

    $tag = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $payload = @{name="Week7 Location $tag";campus='Week7';type='Service';description='Temporary test record';latitude=39.9365;longitude=32.8305;wheelchairAccess='Limited';accessibilityInfo='Ramp';sourceUrl='https://example.org/'}
    foreach ($token in @($student, $manager)) {
        Api POST $path $token $payload -Expected 403 | Out-Null
        Api PUT "$path/$($seeded[0].id)" $token $payload -Expected 403 | Out-Null
        Api DELETE "$path/$($seeded[0].id)" $token -Expected 403 | Out-Null
        Check $true 'Konum yonetimi yalniz yoneticiye acik'
    }
    $created = Api POST $path $admin $payload -Expected 201
    $locationId = $created.id
    $detail = Api GET "$path/$locationId" $student
    Check ($detail.name -eq $payload.name -and $detail.latitude -eq 39.9365 -and $detail.longitude -eq 32.8305 -and $detail.wheelchairAccess -eq 'Limited') 'Eklenen konum koordinat ve erisim bilgisiyle okunur'
    Api POST $path $admin $payload -Expected 409 | Out-Null
    Check $true 'Ayni kampuste ayni ad ikinci kez eklenemez'
    foreach ($case in @(@{name=' '},@{type='Bina'},@{latitude=$null},@{latitude=32.8305;longitude=39.9365},@{wheelchairAccess='Belki'},@{sourceUrl='javascript:alert(1)'})) {
        $bad = $payload.Clone(); foreach ($key in $case.Keys) { $bad[$key] = $case[$key] }
        Api POST $path $admin $bad -Expected 400 | Out-Null
        Api PUT "$path/$locationId" $admin $bad -Expected 400 | Out-Null
        Check $true "Gecersiz alan reddedilir: $($case.Keys -join ', ')"
    }
    $payload.name += ' Updated'; $payload.wheelchairAccess = 'Yes'
    Api PUT "$path/$locationId" $admin $payload -Expected 204 | Out-Null
    $detail = Api GET "$path/$locationId" $student
    Check ($detail.name -eq $payload.name -and $detail.wheelchairAccess -eq 'Yes') 'Konum guncellenir'

    $clubId = (Api POST '/api/clubs' $admin @{name="Week7 Club $tag"} -Expected 201).id
    $event = @{clubId=$clubId;campusLocationId=$locationId;title="Week7 Event $tag";eventDate=[DateTimeOffset]::UtcNow.AddDays(3).ToString('o');capacity=10;status='Published'}
    $eventIds += (Api POST '/api/events' $admin $event -Expected 201).id
    $eventDetail = Api GET "/api/events/$($eventIds[0])" $student
    Check ($eventDetail.campusLocationName -eq $payload.name) 'Etkinlik ayrintisi konum adini gosterir'
    Api DELETE "$path/$locationId" $admin -Expected 409 | Out-Null
    Check ((Api GET "/api/events/$($eventIds[0])" $student).campusLocationId -eq $locationId) 'Etkinlikte kullanilan konum silinmez'

    if ($PortalBaseUrl) {
        $session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $login = Portal '/Account/Login' $session
        Portal '/Account/Login' $session @{Email='admin@ankuapp.test';Password=(Secret 'Seed:AdminPassword');__RequestVerificationToken=(FormToken $login)} | Out-Null
        $edit = Portal "/Events/Edit/$($eventIds[0])" $session
        $select = [regex]::Match($edit, '(?s)<select[^>]*name="CampusLocationId".*?</select>').Value
        Check ($select -match "selected=""selected"" value=""$locationId""" -and [regex]::Matches($select, '<option').Count -gt 20) 'Portal formu konumlari listeler ve mevcut konumu secili getirir'
        $form = @{ClubId=$clubId;CampusLocationId=$seeded[0].id;Title=$event.title;EventDate=(Get-Date).AddDays(4).ToString('yyyy-MM-ddTHH:mm');Capacity=10;Status='Published';__RequestVerificationToken=(FormToken $edit)}
        Portal "/Events/Edit/$($eventIds[0])" $session $form | Out-Null
        Check ((Api GET "/api/events/$($eventIds[0])" $student).campusLocationId -eq $seeded[0].id) 'Portalda secilen konum kaydedilir'
        $form.CampusLocationId = ''; $form.__RequestVerificationToken = FormToken (Portal "/Events/Edit/$($eventIds[0])" $session)
        Portal "/Events/Edit/$($eventIds[0])" $session $form | Out-Null
        Check ($null -eq (Api GET "/api/events/$($eventIds[0])" $student).campusLocationId) 'Portalda konum kaldirilabilir'
    }
}
finally {
    foreach ($id in $eventIds) { Api DELETE "/api/events/$id" $admin -Expected 204 | Out-Null }
    if ($clubId) { Api DELETE "/api/clubs/$clubId" $admin -Expected 204 | Out-Null }
    if ($locationId) {
        Api DELETE "$path/$locationId" $admin -Expected 204 | Out-Null
        Api GET "$path/$locationId" $admin -Expected 404 | Out-Null
    }
    $http.Dispose()
    Write-Host '[OK] Yalniz gecici kayitlar temizlendi; kampus konumlari korundu'
}
Write-Host "Tamamlandi: $script:passed entegrasyon kontrolu basarili."
