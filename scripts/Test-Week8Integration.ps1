param(
    [string]$ApiBaseUrl = 'http://localhost:5080',
    [string]$PortalBaseUrl = '',
    [switch]$CreateStudents
)

# API ayakta olmali; -PortalBaseUrl verilirse portaldaki basvuru sayfasi da denenir.
# -CreateStudents kontenjan yarisini ve giris kilidini dener. Kalici ogrenci hesaplari
# actigi icin yalniz gecici bir veritabaninda kullanin.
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

function Upload([string]$Path, [string]$Token, [string]$FileName, [byte[]]$Bytes, [int]$Expected = 204) {
    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Put, $ApiBaseUrl.TrimEnd('/') + $Path)
    $form = [System.Net.Http.MultipartFormDataContent]::new()
    $form.Add([System.Net.Http.ByteArrayContent]::new($Bytes), 'file', $FileName)
    $request.Content = $form
    $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token)
    $response = $http.SendAsync($request).GetAwaiter().GetResult()
    try { if ([int]$response.StatusCode -ne $Expected) { throw "PUT $Path ($FileName): beklenen $Expected, gelen $([int]$response.StatusCode)" } }
    finally { $response.Dispose(); $request.Dispose() }
}
function Download([string]$Path, [string]$Token) {
    $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $ApiBaseUrl.TrimEnd('/') + $Path)
    $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Token)
    $response = $http.SendAsync($request).GetAwaiter().GetResult()
    try {
        return @{ Status = [int]$response.StatusCode; Type = "$($response.Content.Headers.ContentType)"; Disposition = "$($response.Content.Headers.ContentDisposition)"
            Text = [Text.Encoding]::ASCII.GetString($response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()) }
    } finally { $response.Dispose(); $request.Dispose() }
}
function Login([string]$Email, [string]$Password, [int]$Expected = 200) { return Api POST '/api/auth/login' -Payload @{email=$Email;password=$Password} -Expected $Expected }

$clubIds = @(); $eventIds = @(); $applied = @()
try {
    $admin = (Login 'admin@ankuapp.test' (Secret 'Seed:AdminPassword')).accessToken
    $student = (Login 'ogrenci@ankuapp.test' (Secret 'Seed:StudentPassword')).accessToken
    $manager = (Login 'kulup@ankuapp.test' (Secret 'Seed:ClubPassword')).accessToken
    $tag = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $clubIds += (Api POST '/api/clubs' $admin @{name="Week8 Own $tag";authorizedUserEmail='kulup@ankuapp.test'} -Expected 201).id
    $clubIds += (Api POST '/api/clubs' $admin @{name="Week8 Other $tag"} -Expected 201).id
    function EventBody([int]$ClubId, [string]$Status = 'Published', [int]$Capacity = 5) {
        return @{clubId=$ClubId;title="Week8 $Status $tag";eventDate=[DateTimeOffset]::UtcNow.AddDays(3).ToString('o');capacity=$Capacity;status=$Status}
    }
    $own = (Api POST '/api/events' $admin (EventBody $clubIds[0]) -Expected 201).id; $eventIds += $own
    $other = (Api POST '/api/events' $admin (EventBody $clubIds[1]) -Expected 201).id; $eventIds += $other
    $ownDraft = (Api POST '/api/events' $admin (EventBody $clubIds[0] 'Draft') -Expected 201).id; $eventIds += $ownDraft
    $otherDraft = (Api POST '/api/events' $admin (EventBody $clubIds[1] 'Draft') -Expected 201).id; $eventIds += $otherDraft
    $mine = "/api/events/$own/participation"

    # Taslak gorunurlugu
    Api GET "/api/events/$ownDraft" $manager | Out-Null
    Api GET "/api/events/$otherDraft" $manager -Expected 404 | Out-Null
    Check ((Api GET "/api/events?clubId=$($clubIds[1])" $manager).totalCount -eq 1 -and (Api GET "/api/events?clubId=$($clubIds[0])" $manager).totalCount -eq 2) 'Kulup yetkilisi yalniz kendi kulubunun taslaklarini gorur'
    Check ((Api GET "/api/events?clubId=$($clubIds[1])" $admin).totalCount -eq 2) 'Yonetici butun taslaklari gorur'
    Api GET '/weatherforecast' -Expected 404 | Out-Null
    Check $true 'Sablondan kalan acik uc nokta kaldirildi'

    # Yetki
    foreach ($case in @(@('GET','/api/participations'),@('GET',$mine),@('POST',$mine),@('DELETE',$mine),@('GET',"$mine/document"),@('GET',"/api/events/$own/participants"),@('PUT',"/api/events/$own/participants/1"),@('GET',"/api/events/$own/participants/1/document"))) {
        Api $case[0] $case[1] -Expected 401 | Out-Null
    }
    Check $true 'Butun basvuru uc noktalari JWT ister'
    foreach ($token in @($admin, $manager)) { Api POST $mine $token @{} -Expected 403 | Out-Null }
    Check $true 'Yalniz ogrenci basvurabilir'
    Api GET "/api/events/$own/participants" $student -Expected 403 | Out-Null
    Check $true 'Ogrenci basvuru listesini goremez'

    # Basvuru
    Api POST "/api/events/$ownDraft/participation" $student @{} -Expected 404 | Out-Null
    Api GET "/api/events/$ownDraft/participation" $student -Expected 404 | Out-Null
    Check $true 'Taslak etkinlige basvurulamaz'
    $state = Api GET $mine $student
    Check ($state.canApply -and $state.remaining -eq 5 -and $null -eq $state.application) 'Basvuru oncesi kontenjan ve bos basvuru'
    Api POST $mine $student @{note=('a' * 501)} -Expected 400 | Out-Null
    Check $true 'Uzun not reddedilir'
    $application = Api POST $mine $student @{note='  Katilmak istiyorum  '} -Expected 201; $applied += $own
    Check ($application.status -eq 'Pending' -and $application.note -eq 'Katilmak istiyorum') 'Basvuru bekliyor durumunda acilir'
    Api POST $mine $student @{} -Expected 409 | Out-Null
    $state = Api GET $mine $student
    Check (-not $state.canApply -and $state.occupied -eq 1 -and $state.remaining -eq 4) 'Ikinci basvuru reddedilir ve yer bir kez sayilir'
    Check ((Api GET "/api/events/$own" $student).occupied -eq 1) 'Etkinlik ayrintisi dolu yeri gosterir'
    Check (@((Api GET '/api/participations' $student).items | Where-Object { $_.eventId -eq $own -and $_.clubName -eq "Week8 Own $tag" }).Count -eq 1) 'Basvurularim listesi'

    # Belge
    $pdf = [Text.Encoding]::ASCII.GetBytes("%PDF-1.4 $tag")
    Upload "$mine/document" $student 'sahte.pdf' ([Text.Encoding]::ASCII.GetBytes('<html>')) 400
    Upload "$mine/document" $student 'sayfa.html' $pdf 400
    Upload "$mine/document" $student 'bos.pdf' ([byte[]]@()) 400
    $big = New-Object byte[] (5MB + 1); [Array]::Copy($pdf, $big, $pdf.Length)
    Upload "$mine/document" $student 'buyuk.pdf' $big 400
    Check $true 'Sahte, izinsiz, bos ve 5 MB ustu belge reddedilir'
    Upload "$mine/document" $student 'belge.pdf' $pdf
    $file = Download "$mine/document" $student
    Check ($file.Status -eq 200 -and $file.Text -eq "%PDF-1.4 $tag" -and $file.Type -eq 'application/pdf' -and $file.Disposition -like 'attachment*belge.pdf*') 'Belge yuklenir ve ek olarak iner'

    # Karar
    $list = Api GET "/api/events/$own/participants?status=Pending" $manager
    Check ($list.totalCount -eq 1 -and $list.items[0].email -eq 'ogrenci@ankuapp.test' -and $list.items[0].documentName -eq 'belge.pdf') 'Kulup yetkilisi kendi etkinliginin basvurusunu gorur'
    $path = "/api/events/$own/participants/$($application.id)"
    Check ((Download "$path/document" $manager).Status -eq 200 -and (Download "$path/document" $student).Status -eq 403) 'Basvuru belgesini yetkili indirir, ogrenci bu yoldan indiremez'
    Api POST "/api/events/$other/participation" $student @{} -Expected 201 | Out-Null; $applied += $other
    $otherId = (Api GET "/api/events/$other/participants" $admin).items[0].id
    Api GET "/api/events/$other/participants" $manager -Expected 403 | Out-Null
    Api PUT "/api/events/$other/participants/$otherId" $manager @{status='Approved'} -Expected 403 | Out-Null
    Api GET "/api/events/$other/participants/$otherId/document" $manager -Expected 403 | Out-Null
    Api PUT "/api/events/$own/participants/$otherId" $manager @{status='Approved'} -Expected 404 | Out-Null
    Check $true 'Kulup yetkilisi baska kulubun basvurusuna erisemez'
    Api PUT $path $student @{status='Approved'} -Expected 403 | Out-Null
    Api PUT $path $manager @{status='Pending'} -Expected 400 | Out-Null
    Api GET "/api/events/$own/participants?status=Belki" $manager -Expected 400 | Out-Null
    Api GET "/api/events/$own/participants?page=0" $manager -Expected 400 | Out-Null
    Check $true 'Ogrenci karar veremez; gecersiz karar, filtre ve sayfa reddedilir'
    Api PUT $path $manager @{status='Approved'} -Expected 204 | Out-Null
    $state = Api GET $mine $student
    Check ($state.application.status -eq 'Approved' -and $state.application.decidedAt) 'Onay ogrenciye yansir'
    Upload "$mine/document" $student 'yeni.pdf' $pdf 409
    Check $true 'Karardan sonra belge degistirilemez'

    # Etkinlik kurallari
    Api DELETE "/api/events/$own" $manager -Expected 409 | Out-Null
    Check ((Api GET "/api/events/$own" $student).occupied -eq 1) 'Basvurusu olan etkinlik silinmez'
    Api DELETE $mine $student -Expected 204 | Out-Null
    Check ((Download "$path/document" $manager).Status -eq 404 -and (Api GET $mine $student).occupied -eq 0) 'Geri cekilen basvuru yeri bosaltir ve belgeyi siler'
    Api PUT $path $manager @{status='Approved'} -Expected 409 | Out-Null
    Api DELETE $mine $student -Expected 404 | Out-Null
    Check $true 'Geri cekilen basvuru onaylanamaz ve ikinci kez cekilemez'
    $again = Api POST $mine $student @{} -Expected 201
    Check ($again.id -eq $application.id -and $again.status -eq 'Pending' -and $null -eq $again.note) 'Geri ceken ogrenci yeniden basvurabilir'
    Api PUT $path $manager @{status='Rejected'} -Expected 204 | Out-Null
    Api POST $mine $student @{} -Expected 409 | Out-Null
    Api DELETE $mine $student -Expected 409 | Out-Null
    Check ((Api GET $mine $student).occupied -eq 0) 'Reddedilen ogrenci yeniden basvuramaz, yeri bosalir'
    Api PUT $path $admin @{status='Approved'} -Expected 204 | Out-Null
    $cancelled = EventBody $clubIds[0] 'Cancelled'
    Api PUT "/api/events/$own" $manager $cancelled -Expected 204 | Out-Null
    Api PUT $path $manager @{status='Rejected'} -Expected 409 | Out-Null
    Check (-not (Api GET $mine $student).canApply) 'Iptal edilen etkinlikte karar ve basvuru kapanir'
    Api PUT "/api/events/$own" $manager (EventBody $clubIds[0]) -Expected 204 | Out-Null

    # Kulup takibi ve bildirimler
    $follow = "/api/clubs/$($clubIds[0])/follow"
    Api PUT $follow -Expected 401 | Out-Null
    foreach ($token in @($admin, $manager)) { Api PUT $follow $token -Expected 403 | Out-Null }
    Api PUT '/api/clubs/2147483647/follow' $student -Expected 404 | Out-Null
    Check $true 'Yalniz ogrenci var olan kulubu takip eder'
    foreach ($i in 1..2) { Api PUT $follow $student -Expected 204 | Out-Null }
    $club = Api GET "/api/clubs/$($clubIds[0])" $student
    $listed = Api GET '/api/clubs' $student | ForEach-Object { $_ } | Where-Object { $_.id -eq $clubIds[0] }
    Check ($club.isFollowing -and $club.followerCount -eq 1 -and $listed.isFollowing -and $listed.followerCount -eq 1) 'Takip bir kez sayilir, liste ve ayrintida gorunur'
    Check (-not (Api GET "/api/clubs/$($clubIds[0])" $manager).isFollowing) 'Takip durumu kisiye ozeldir'
    function Mine([string]$Type) { return @((Api GET '/api/notifications' $student).items | Where-Object { $_.type -eq $Type -and $_.eventId -in $eventIds }) }
    Check (@(Mine 'NewEvent' | Where-Object { $_.eventId -eq $ownDraft }).Count -eq 0) 'Taslak etkinlik bildirilmez'
    Api PUT "/api/events/$ownDraft" $manager (EventBody $clubIds[0]) -Expected 204 | Out-Null
    $new = @(Mine 'NewEvent' | Where-Object { $_.eventId -eq $ownDraft })
    Check ($new.Count -eq 1 -and $new[0].isNew -and $new[0].source -eq "Week8 Own $tag") 'Takip edilen kulubun yayimladigi etkinlik bildirilir'
    Api PUT "/api/events/$otherDraft" $admin (EventBody $clubIds[1]) -Expected 204 | Out-Null
    Check (@(Mine 'NewEvent' | Where-Object { $_.eventId -in $other, $otherDraft }).Count -eq 0) 'Takip edilmeyen kulubun etkinligi bildirilmez'
    Check (@(Mine 'ApplicationApproved' | Where-Object { $_.eventId -eq $own }).Count -eq 1) 'Basvuru karari bildirilir'
    $seenUntil = (Api GET '/api/notifications' $student).items[0].date
    Api PUT '/api/notifications/seen' $student @{until=$seenUntil} -Expected 204 | Out-Null
    Check ((Api GET '/api/notifications' $student).unreadCount -eq 0) 'Gorulen bildirimler okunmus sayilir'
    Api PUT '/api/notifications/seen' $student @{} -Expected 400 | Out-Null
    Api PUT '/api/notifications/seen' $student @{until='2020-01-01T00:00:00Z'} -Expected 204 | Out-Null
    Check ((Api GET '/api/notifications' $student).unreadCount -eq 0) 'Eski okunma zamani yenisini geri almaz'
    Api PUT "/api/events/$own" $manager $cancelled -Expected 204 | Out-Null
    $state = Api GET '/api/notifications' $student
    Check ($state.unreadCount -eq 1 -and $state.items[0].type -eq 'EventCancelled' -and $state.items[0].eventId -eq $own) 'Basvurulan etkinligin iptali yeni bildirim olur'
    Api PUT "/api/events/$own" $manager (EventBody $clubIds[0]) -Expected 204 | Out-Null
    foreach ($i in 1..2) { Api DELETE $follow $student -Expected 204 | Out-Null }
    Check ((Api GET "/api/clubs/$($clubIds[0])" $student).followerCount -eq 0 -and @(Mine 'NewEvent').Count -eq 0) 'Takip birakilinca kulubun bildirimleri kalkar'
    Api PUT $follow $student -Expected 204 | Out-Null
    Check (@(Mine 'NewEvent').Count -eq 0) 'Takipten once yayimlanan etkinlik bildirilmez'
    Api GET '/api/notifications' -Expected 401 | Out-Null
    Check ($null -ne (Api GET '/api/notifications' $manager).items) 'Bildirimler JWT ister, diger roller de okuyabilir'

    if ($CreateStudents) {
        $password = 'Aa1!' + [Guid]::NewGuid().ToString('N')
        $tokens = foreach ($i in 1..8) {
            $email = "week8-$tag-$i@ankuapp.test"
            Api POST '/api/auth/register' -Payload @{fullName="Week8 Ogrenci $i";email=$email;password=$password} -Expected 201 | Out-Null
            (Login $email $password).accessToken
        }
        $race = (Api POST '/api/events' $admin (EventBody $clubIds[0] 'Published' 3) -Expected 201).id; $eventIds += $race
        $tasks = foreach ($token in $tokens) {
            $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Post, "$($ApiBaseUrl.TrimEnd('/'))/api/events/$race/participation")
            $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $token)
            $request.Content = [System.Net.Http.StringContent]::new('{}', [Text.Encoding]::UTF8, 'application/json')
            $http.SendAsync($request)
        }
        $codes = @($tasks | ForEach-Object { [int]$_.GetAwaiter().GetResult().StatusCode })
        Check (@($codes | Where-Object { $_ -eq 201 }).Count -eq 3 -and @($codes | Where-Object { $_ -eq 409 }).Count -eq 5) 'Ayni anda gelen 8 basvurudan yalniz 3 kontenjan kadari kabul edilir'
        Api PUT "/api/events/$race" $manager (EventBody $clubIds[0] 'Published' 2) -Expected 409 | Out-Null
        Check $true 'Kontenjan dolu yerin altina dusurulemez'
        $people = (Api GET "/api/events/$race/participants" $manager).items
        Api PUT "/api/events/$race/participants/$($people[0].id)" $manager @{status='Rejected'} -Expected 204 | Out-Null
        $late = $tokens | Where-Object { (Api GET "/api/events/$race/participation" $_).canApply } | Select-Object -First 1
        Api POST "/api/events/$race/participation" $late @{} -Expected 201 | Out-Null
        Api PUT "/api/events/$race/participants/$($people[0].id)" $manager @{status='Approved'} -Expected 409 | Out-Null
        Check $true 'Yeri dolan ret karari onaya cevrilemez'
        foreach ($person in (Api GET "/api/events/$race/participants?status=Pending" $manager).items) { Api PUT "/api/events/$race/participants/$($person.id)" $manager @{status='Rejected'} -Expected 204 | Out-Null }

        $email = "week8-$tag-1@ankuapp.test"
        foreach ($i in 1..4) { Login $email 'yanlis' 401 | Out-Null }
        Login $email $password | Out-Null
        foreach ($i in 1..5) { Login $email 'yanlis' 401 | Out-Null }
        Login $email $password 429 | Out-Null
        Login "week8-$tag-2@ankuapp.test" $password | Out-Null
        Check $true 'Bes hatali deneme yalniz o hesabi kilitler; basarili giris sayaci sifirlar'
    }

    if ($PortalBaseUrl) {
        $session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
        $login = Portal '/Account/Login' $session
        Portal '/Account/Login' $session @{Email='kulup@ankuapp.test';Password=(Secret 'Seed:ClubPassword');__RequestVerificationToken=(FormToken $login)} | Out-Null
        Check ((Portal "/Events/Details/$own" $session).Contains("/Events/Participants/$own")) 'Portal ayrintisi basvurulara baglanir'
        Api PUT $path $manager @{status='Rejected'} -Expected 204 | Out-Null
        $html = Portal "/Events/Participants/$own" $session
        Check ($html.Contains('ogrenci@ankuapp.test') -and $html.Contains('value="Approved"') -and -not $html.Contains('value="Rejected"')) 'Portal basvuruyu ve uygun karari listeler'
        Portal "/Events/DecideParticipant/$own" $session @{participantId=$application.id;decision='Approved';pageNumber=1;__RequestVerificationToken=(FormToken $html)} | Out-Null
        Check ((Api GET $mine $student).application.status -eq 'Approved') 'Portaldan verilen onay ogrenciye yansir'
        Api DELETE $mine $student -Expected 204 | Out-Null
        Api POST $mine $student @{} -Expected 201 | Out-Null
        Upload "$mine/document" $student 'portal.pdf' $pdf
        $response = Invoke-WebRequest "$($PortalBaseUrl.TrimEnd('/'))/Events/ParticipantDocument/${own}?participantId=$($application.id)" -UseBasicParsing -WebSession $session -TimeoutSec 30
        Check ("$($response.Headers['Content-Disposition'])" -like 'attachment*portal.pdf*' -and $response.RawContentLength -eq $pdf.Length) 'Portal belgeyi indirir'
        $denied = Invoke-WebRequest "$($PortalBaseUrl.TrimEnd('/'))/Events/Participants/$other" -UseBasicParsing -WebSession $session -TimeoutSec 30
        Check (-not $denied.Content.Contains('ogrenci@ankuapp.test')) 'Portal baska kulubun basvurularini gostermez'
    }
}
finally {
    foreach ($id in $applied) { if ((Api GET "/api/events/$id/participation" $student).application.status -in 'Pending', 'Approved') { Api DELETE "/api/events/$id/participation" $student -Expected 204 | Out-Null } }
    foreach ($id in $eventIds) { Api DELETE "/api/events/$id" $admin -Expected 204 | Out-Null }
    foreach ($id in $clubIds) { Api DELETE "/api/clubs/$id" $admin -Expected 204 | Out-Null }
    $http.Dispose()
    Write-Host '[OK] Gecici kulup, etkinlik, basvuru ve belgeler temizlendi'
}
Write-Host "Tamamlandi: $script:passed entegrasyon kontrolu basarili."
