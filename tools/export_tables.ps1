# Auto-generated table exporter. UTF-8 BOM. Chinese via codepoints only.
$ErrorActionPreference = 'Stop'
$Root = Resolve-Path (Join-Path $PSScriptRoot '..')
$NumPath = Join-Path $Root 'data\数值表.xlsx'
$DocPath = Join-Path $Root 'data\文档表.xlsx'
$OutDir = Join-Path $Root 'data\export'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Add-Type -AssemblyName System.Web.Extensions
$Serializer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$Serializer.MaxJsonLength = [int]::MaxValue

function Z([int[]]$cps) { return (-join ($cps | ForEach-Object { [char]$_ })) }
$ZH = @{
  Connected = (Z 0x5DF2,0x63A5,0x5165)
  Status = (Z 0x63A5,0x5165)
  Content = (Z 0x6B63,0x6587)
  ContentAlt = (Z 0x5185,0x5BB9)
  Name = (Z 0x540D,0x79F0)
  Title = (Z 0x79F0,0x53F7)
  Level = (Z 0x7B49,0x7EA7)
  HP = (Z 0x751F,0x547D)
  MP = (Z 0x9B54,0x529B)
  Atk = (Z 0x653B,0x51FB)
  Def = (Z 0x9632,0x5FA1)
  Spd = (Z 0x901F,0x5EA6)
  Elem = (Z 0x5C5E,0x6027)
  Trait = (Z 0x7279,0x6027)
  Race = (Z 0x79CD,0x65CF)
  Key = (Z 0x952E)
  Val = (Z 0x503C)
  CharId = ((Z 0x89D2,0x8272) + 'id')
  ExpNext = (Z 0x5347,0x5230,0x4E0B,0x4E00,0x7EA7,0x6240,0x9700,0x7ECF,0x9A8C)
  MonRank = (Z 0x602A,0x7269,0x7EA7,0x522B)
  Pos = (Z 0x4F4D,0x7F6E)
  Gold = (Z 0x91D1,0x5E01)
  Exp = (Z 0x7ECF,0x9A8C)
  DropItem = (Z 0x6389,0x843D,0x9053,0x5177)
  DropCount = (Z 0x6389,0x843D,0x6570,0x91CF)
  DropRate = (Z 0x6389,0x843D,0x6982,0x7387)
  OwnerType = (Z 0x6301,0x6709,0x8005,0x7C7B,0x578B)
  OwnerId = ((Z 0x6301,0x6709,0x8005) + 'id')
  SkillId = ((Z 0x6280,0x80FD) + 'id')
  Order = (Z 0x987A,0x5E8F)
  SkillFx = (Z 0x6280,0x80FD,0x6548,0x679C)
  Hit = (Z 0x547D,0x4E2D)
  Prio = (Z 0x5148,0x5236)
  HitCount = (Z 0x653B,0x51FB,0x6B21,0x6570)
  Target = (Z 0x76EE,0x6807)
  Weapon = (Z 0x6B66,0x5668)
  Note = (Z 0x5907,0x6CE8)
  Grade = (Z 0x7EA7,0x522B)
  Effect = (Z 0x6548,0x679C)
  Chance = (Z 0x6982,0x7387)
  Param = (Z 0x53C2,0x6570)
  NumVal = (Z 0x6570,0x503C)
  Dur = (Z 0x6301,0x7EED)
  Explain = (Z 0x8BF4,0x660E)
  GearType = (Z 0x88C5,0x5907,0x7C7B,0x578B)
  WearLevel = (Z 0x7A7F,0x6234,0x7B49,0x7EA7)
  Price = (Z 0x552E,0x4EF7)
  Quality = (Z 0x54C1,0x8D28)
  Crit = (Z 0x66B4,0x51FB)
  Tough = (Z 0x97E7,0x6027)
  Dodge = (Z 0x95EA,0x907F)
  Cat = (Z 0x5206,0x7C7B)
  HealHP = (Z 0x56DE,0x590D,0x751F,0x547D)
  HealMP = (Z 0x56DE,0x590D,0x9B54,0x529B)
  Shop = (Z 0x5546,0x5E97)
  ItemId = ((Z 0x9053,0x5177) + 'id')
  ShopMap = (Z 0x5546,0x5E97,0x4F4D,0x7F6E)
  ShopUnlock = (Z 0x5F00,0x542F,0x6761,0x4EF6)
  TypeCol = (Z 0x7C7B,0x578B)
  Parent = (Z 0x7236,0x5730,0x56FE)
  Width = (Z 0x5BBD)
  Height = (Z 0x9AD8)
  SpawnX = ((Z 0x9ED8,0x8BA4,0x51FA,0x751F) + 'X')
  SpawnY = ((Z 0x9ED8,0x8BA4,0x51FA,0x751F) + 'Y')
  Facing = (Z 0x9ED8,0x8BA4,0x671D,0x5411)
  Unlock = (Z 0x89E3,0x9501,0x6761,0x4EF6)
  EncRate = (Z 0x9047,0x602A,0x7387)
  EncMon = (Z 0x9047,0x602A,0x7387) # same chars; monster sheet column
  MonActs = (Z 0x884C,0x52A8,0x6B21,0x6570) # 行动次数
  MonSkills = (Z 0x6280,0x80FD) # 技能
  MonCdDiv = (Z 0x51B7,0x5374,0x9664,0x6570) # 冷却除数
  MonAI = (Z 0x0041,0x0049,0x7C7B,0x578B) # AI类型 (A I 类型)
  MapSrc = (Z 0x5730,0x56FE,0x6570,0x636E,0x6E90)
  Tip = (Z 0x63D0,0x793A)
  RaceId = ((Z 0x79CD,0x65CF) + 'id')
  SheetMap = (Z 0x5730,0x56FE)
  SheetRules = (Z 0x6218,0x6597,0x89C4,0x5219)
  SheetChar = (Z 0x89D2,0x8272)
  SheetLevel = (Z 0x7B49,0x7EA7)
  SheetMon = (Z 0x602A,0x7269)
  SheetLearn = (Z 0x5B66,0x4F1A,0x6280,0x80FD)
  SheetSkill = (Z 0x6280,0x80FD)
  SheetSkillFx = (Z 0x6280,0x80FD,0x6548,0x679C)
  SheetGearType = (Z 0x88C5,0x5907,0x7C7B,0x578B)
  SheetGear = (Z 0x88C5,0x5907)
  SheetItem = (Z 0x9053,0x5177)
  SheetShop = (Z 0x5546,0x5E97)
  SheetTrait = (Z 0x7279,0x6027)
  SheetRace = (Z 0x79CD,0x65CF)
  SheetRaceItem = (Z 0x79CD,0x65CF,0x9053,0x5177)
  SheetStoryFlag = (Z 0x526F,0x60C5,0x6807,0x8BB0)
  SheetNpc = 'NPC'
  NpcName = (Z 0x540D,0x5B57)
  SheetDialog = (Z 0x5BF9,0x8BDD)
  SheetDialogChoice = (Z 0x5BF9,0x8BDD,0x9009,0x9879)
  SheetEvent = (Z 0x4E8B,0x4EF6)
  SheetQuest = (Z 0x4EFB,0x52A1)
  SheetQuestObj = (Z 0x4EFB,0x52A1,0x76EE,0x6807)
  DefaultVal = (Z 0x9ED8,0x8BA4,0x503C)
  Abandon = (Z 0x53EF,0x653E,0x5F03)
  AutoStart = (Z 0x81EA,0x52A8,0x63A5,0x53D6)
  NameKey = (Z 0x540D,0x79F0,0x952E)
  DescKey = (Z 0x7B80,0x4ECB,0x952E)
  QuestId = ((Z 0x4EFB,0x52A1) + 'id')
  GuideKey = (Z 0x5F15,0x5BFC,0x952E)
  RewardGold = (Z 0x5956,0x52B1,0x91D1,0x5E01)
  RewardExp = (Z 0x5956,0x52B1,0x7ECF,0x9A8C)
  RewardItems = (Z 0x5956,0x52B1,0x9053,0x5177)
  Trigger = (Z 0x89E6,0x53D1)
  TriggerArg = (Z 0x89E6,0x53D1,0x53C2,0x6570)
  Cond = (Z 0x6761,0x4EF6)
  Action = (Z 0x52A8,0x4F5C)
  Mode = (Z 0x6A21,0x5F0F)
  TextKey = (Z 0x6587,0x672C,0x952E)
  Speaker = (Z 0x8BF4,0x8BDD,0x8005)
  Expr = (Z 0x8868,0x60C5)
  NextNode = (Z 0x4E0B,0x4E00,0x8282,0x70B9)
  EndEvent = (Z 0x7ED3,0x675F,0x4E8B,0x4EF6)
  DialogId = ((Z 0x5BF9,0x8BDD) + 'id')
  JumpId = (Z 0x8DF3,0x8F6C,0x69FD)
  AfterEvent = (Z 0x9009,0x540E,0x4E8B,0x4EF6)
  Yes = (Z 0x662F)
}

function Write-JsonFile([string]$Path, $Object) {
  $json = $Serializer.Serialize($Object)
  [System.IO.File]::WriteAllText($Path, $json, (New-Object System.Text.UTF8Encoding $false))
  Write-Host ("wrote " + (Split-Path $Path -Leaf))
}
function Get-CellText($ws, $r, $c) { return ([string]$ws.Cells.Item($r, $c).Text).Trim() }
function Find-HeaderRow($ws, $keys) {
  $used = [Math]::Max(20, [int]$ws.UsedRange.Rows.Count)
  for ($r = 1; $r -le [Math]::Min($used, 30); $r++) {
    for ($c = 1; $c -le 20; $c++) {
      $v = Get-CellText $ws $r $c
      if ($keys -contains $v) { return $r }
    }
  }
  return 2
}
function Read-SheetRows($ws, $headerKeys) {
  $headerRow = Find-HeaderRow $ws $headerKeys
  $headers = @()
  for ($c = 1; $c -le 40; $c++) {
    $h = Get-CellText $ws $headerRow $c
    if ($h -eq '' -and $c -gt 1) {
      $more = $false
      for ($k = $c; $k -le [Math]::Min($c+2,40); $k++) { if ((Get-CellText $ws $headerRow $k) -ne '') { $more = $true; break } }
      if (-not $more) { break }
    }
    $headers += $h
  }
  $rows = @()
  $maxR = [int]$ws.UsedRange.Rows.Count
  for ($r = $headerRow + 1; $r -le $maxR; $r++) {
    $obj = @{}
    $any = $false
    for ($i = 0; $i -lt $headers.Count; $i++) {
      $h = $headers[$i]; if ($h -eq '') { continue }
      $v = Get-CellText $ws $r ($i + 1)
      $obj[$h] = $v
      if ($v -ne '') { $any = $true }
    }
    if ($any) { $rows += ,$obj }
  }
  return @{ headers = $headers; rows = $rows }
}
function RGet($row, $key) { if ($null -eq $row) { return '' }; if ($row.ContainsKey($key)) { return [string]$row[$key] }; return '' }
function Is-Connected($row) { return ((RGet $row $ZH.Status) -eq $ZH.Connected) }
function To-Int($v, $default = 0) {
  if ($null -eq $v -or $v -eq '') { return $default }
  $n = 0; if ([int]::TryParse([string]$v, [ref]$n)) { return $n }
  $d = 0.0
  if ([double]::TryParse([string]$v, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { return [int][Math]::Floor($d) }
  return $default
}
function To-Float($v, $default = 0.0) {
  if ($null -eq $v -or $v -eq '') { return $default }
  $d = 0.0
  $s = ([string]$v).Replace(',', '.')
  if ([double]::TryParse($s, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { return $d }
  return $default
}

$AnimMap = @{ bite='teeth'; jnzhengbang='clam'; jnseyou='heart'; jnshuiqiang='water'; jnwuyazuofeiji='spin'; jnkunbang='rope'; jnbaoji='egg'; jnjucilangzhinu='spear'; jnjinjibaoza='bandage' }
$TypeToSlot = @{ sword='weapon'; axe='weapon'; spear='weapon'; bow='weapon'; staff='weapon'; shield='shield'; armor='shirt'; trousers='pants'; glove='gloves'; boots='boots' }

Write-Host 'Opening Excel...'
$xl = New-Object -ComObject Excel.Application
$xl.Visible = $false; $xl.DisplayAlerts = $false
$wb = $xl.Workbooks.Open($NumPath)
$script:sheets = @{}
foreach ($ws in $wb.Worksheets) { $script:sheets[$ws.Name] = $ws }
function Sheet([string]$name) { if (-not $script:sheets.ContainsKey($name)) { throw "Missing sheet: $name" }; return $script:sheets[$name] }


# maps
$mapData = Read-SheetRows (Sheet $ZH.SheetMap) @('id')
$maps = @()
foreach ($row in $mapData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'
  if ($id -eq '') { continue }
  $er = RGet $row $ZH.EncRate
  $maps += ,@{
    id=$id; name=(RGet $row $ZH.Name); type=(RGet $row $ZH.TypeCol); parent=(RGet $row $ZH.Parent)
    cols=(To-Int (RGet $row $ZH.Width) 0); rows=(To-Int (RGet $row $ZH.Height) 0)
    spawn_x=(To-Int (RGet $row $ZH.SpawnX) 0); spawn_y=(To-Int (RGet $row $ZH.SpawnY) 0)
    facing=$(if ((RGet $row $ZH.Facing) -ne '') { RGet $row $ZH.Facing } else { 'down' })
    unlock=(RGet $row $ZH.Unlock); bgm=(RGet $row 'BGM')
    encounter_rate=$(if ($er -eq '') { $null } else { To-Float $er $null })
    source=(RGet $row $ZH.MapSrc); note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'maps.json') @{ maps = $maps }

# rules
$ruleData = Read-SheetRows (Sheet $ZH.SheetRules) @($ZH.Key)
$rules = @{}
$wantRules = @('start_gold','sell_divisor','sell_min','defeat_gold_keep','flee_rank_1','flee_rank_2','flee_rank_3','flee_rank_4','flee_level_gap','crit_base','crit_point','crit_cap','crit_mult','hit_point','elem_adv','elem_dis','damage_min')
foreach ($row in $ruleData.rows) {
  $k = RGet $row $ZH.Key
  if ($k -eq '' -or $wantRules -notcontains $k) { continue }
  if (-not (Is-Connected $row)) { continue }
  $rules[$k] = RGet $row $ZH.Val
}
if (-not $rules.ContainsKey('start_gold')) { $rules['start_gold'] = '2000' }
if (-not $rules.ContainsKey('sell_divisor')) { $rules['sell_divisor'] = '2' }
if (-not $rules.ContainsKey('sell_min')) { $rules['sell_min'] = '1' }
if (-not $rules.ContainsKey('defeat_gold_keep')) { $rules['defeat_gold_keep'] = '0.5' }
Write-JsonFile (Join-Path $OutDir 'rules.json') $rules

# characters
$charData = Read-SheetRows (Sheet $ZH.SheetChar) @('id')
$characters = @()
foreach ($row in $charData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $characters += ,@{
    id=$id; name=(RGet $row $ZH.Name); title=(RGet $row $ZH.Title); level=(To-Int (RGet $row $ZH.Level) 1)
    max_hp=(To-Int (RGet $row $ZH.HP) 1); max_mp=(To-Int (RGet $row $ZH.MP) 0)
    atk=(To-Int (RGet $row $ZH.Atk) 0); def=(To-Int (RGet $row $ZH.Def) 0); spd=(To-Int (RGet $row $ZH.Spd) 0)
    element=(RGet $row $ZH.Elem); trait=(RGet $row $ZH.Trait); race=(RGet $row $ZH.Race)
    crit=0; tough=0; hit=0; dodge=0; exp=0
  }
}
Write-JsonFile (Join-Path $OutDir 'characters.json') @{ characters = $characters }

# levels
$lvData = Read-SheetRows (Sheet $ZH.SheetLevel) @($ZH.CharId)
$levels = @{}
foreach ($row in $lvData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $cid = RGet $row $ZH.CharId; if ($cid -eq '') { continue }
  if (-not $levels.ContainsKey($cid)) { $levels[$cid] = @() }
  $levels[$cid] += ,@((To-Int (RGet $row $ZH.ExpNext) 100),(To-Int (RGet $row $ZH.HP) 1),(To-Int (RGet $row $ZH.MP) 0),(To-Int (RGet $row $ZH.Atk) 0),(To-Int (RGet $row $ZH.Def) 0),(To-Int (RGet $row $ZH.Spd) 0))
}
Write-JsonFile (Join-Path $OutDir 'levels.json') $levels

# monsters
$monData = Read-SheetRows (Sheet $ZH.SheetMon) @('id')
$monsters = @()
foreach ($row in $monData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $skillsRaw = RGet $row $ZH.MonSkills
  $skillIds = @()
  if ($skillsRaw -ne '') {
    foreach ($part in ($skillsRaw -split '[;；]')) {
      $sid = $part.Trim()
      if ($sid -ne '') { $skillIds += $sid }
    }
  }
  $monsters += ,@{
    id=$id; name=(RGet $row $ZH.Name); rank=(To-Int (RGet $row $ZH.MonRank) 1); spawn_text=(RGet $row $ZH.Pos)
    encounter_rate=(To-Float (RGet $row $ZH.EncRate) 1.0)
    max_hp=(To-Int (RGet $row $ZH.HP) 1); atk=(To-Int (RGet $row $ZH.Atk) 0); def=(To-Int (RGet $row $ZH.Def) 0); spd=(To-Int (RGet $row $ZH.Spd) 0)
    gold=(To-Int (RGet $row $ZH.Gold) 0); exp=(To-Int (RGet $row $ZH.Exp) 0)
    drop_item=(RGet $row $ZH.DropItem); drop_count=(To-Int (RGet $row $ZH.DropCount) 1); drop_rate=(To-Int (RGet $row $ZH.DropRate) 100)
    element=(RGet $row $ZH.Elem); level=1; crit=0; tough=0; hit=0; dodge=0
    acts=(To-Int (RGet $row $ZH.MonActs) 1)
    skills=$skillIds
    cd_divisor=(To-Int (RGet $row $ZH.MonCdDiv) 0)
    ai=$(if ((RGet $row $ZH.MonAI) -ne '') { RGet $row $ZH.MonAI } else { 'aggressive' })
  }
}
$byId = @{}; $uniq = @(); foreach ($m in $monsters) { if ($byId.ContainsKey($m.id)) { continue }; $byId[$m.id] = $true; $uniq += ,$m }; $monsters = $uniq
Write-JsonFile (Join-Path $OutDir 'monsters.json') @{ monsters = $monsters }

# learn
$learnData = Read-SheetRows (Sheet $ZH.SheetLearn) @($ZH.OwnerType)
$learn = @()
foreach ($row in $learnData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $learn += ,@{ owner_type=(RGet $row $ZH.OwnerType); owner_id=(RGet $row $ZH.OwnerId); skill_id=(RGet $row $ZH.SkillId); order=(To-Int (RGet $row $ZH.Order) 1) }
}
Write-JsonFile (Join-Path $OutDir 'learn_skills.json') @{ learn = $learn }

# skill effects
$fxData = Read-SheetRows (Sheet $ZH.SheetSkillFx) @($ZH.SkillId)
$skillEffects = @()
foreach ($row in $fxData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $sid = RGet $row $ZH.SkillId; if ($sid -eq '') { continue }
  $skillEffects += ,@{ skill_id=$sid; effect=(RGet $row $ZH.Effect); chance=(To-Int (RGet $row $ZH.Chance) 100); param=(RGet $row $ZH.Param); value=(To-Int (RGet $row $ZH.NumVal) 0); duration=(To-Int (RGet $row $ZH.Dur) 0); note=(RGet $row $ZH.Note) }
}
Write-JsonFile (Join-Path $OutDir 'skill_effects.json') @{ effects = $skillEffects }

# skills
$skData = Read-SheetRows (Sheet $ZH.SheetSkill) @('id')
$skills = @()
foreach ($row in $skData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $sid = RGet $row 'id'; if ($sid -eq '') { continue }
  $atkPercent = 0; $kind = 'attack'
  $fxOf = @($skillEffects | Where-Object { $_.skill_id -eq $sid })
  foreach ($fx in $fxOf) { if ($fx.effect -eq 'damage' -and $fx.param -eq 'atkPercent') { $atkPercent = [int]$fx.value } }
  $hasDamage = ($fxOf | Where-Object { $_.effect -eq 'damage' }).Count -gt 0
  $hasHeal = ($fxOf | Where-Object { $_.effect -eq 'heal' }).Count -gt 0
  if ($hasHeal -and -not $hasDamage) { $kind = 'heal' } elseif ((-not $hasDamage) -and (-not $hasHeal)) { $kind = 'status' } else { $kind = 'attack' }
  # keep Chinese kind labels for UI compatibility
  $kindZh = @{ attack=(Z 0x653B,0x51FB); heal=(Z 0x56DE,0x590D); status=(Z 0x53D8,0x5316) }[$kind]
  $anim = ''; if ($AnimMap.ContainsKey($sid)) { $anim = $AnimMap[$sid] }
  $skills += ,@{
    id=$sid; name=(RGet $row $ZH.Name); mp=(To-Int (RGet $row $ZH.MP) 0); hit=(To-Int (RGet $row $ZH.Hit) 100)
    atk_percent=$atkPercent; element=(RGet $row $ZH.Elem); kind=$kindZh; effect_text=(RGet $row $ZH.SkillFx)
    grade=(To-Int (RGet $row $ZH.Grade) 1); weapon=$(if ((RGet $row $ZH.Weapon) -ne '') { RGet $row $ZH.Weapon } else { 'any' })
    target=$(if ((RGet $row $ZH.Target) -ne '') { RGet $row $ZH.Target } else { 'enemy' })
    anim=$anim; priority=(To-Int (RGet $row $ZH.Prio) 0); hits=(RGet $row $ZH.HitCount)
  }
}
Write-JsonFile (Join-Path $OutDir 'skills.json') @{ skills = $skills }

# gear types
$gtData = Read-SheetRows (Sheet $ZH.SheetGearType) @('id')
$gearTypes = @()
foreach ($row in $gtData.rows) {
  $tid = RGet $row 'id'; if ($tid -eq '') { continue }
  $slot = ''; if ($TypeToSlot.ContainsKey($tid)) { $slot = $TypeToSlot[$tid] }
  $gearTypes += ,@{ id=$tid; name=(RGet $row $ZH.Name); slot=$slot; note=(RGet $row $ZH.Explain) }
}
Write-JsonFile (Join-Path $OutDir 'gear_types.json') @{ types = $gearTypes }

# gear
$gearData = Read-SheetRows (Sheet $ZH.SheetGear) @('id')
$gear = @()
foreach ($row in $gearData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $gid = RGet $row 'id'; if ($gid -eq '') { continue }
  $type = RGet $row $ZH.GearType
  $slot = ''; if ($TypeToSlot.ContainsKey($type)) { $slot = $TypeToSlot[$type] }
  $gear += ,@{
    id=$gid; name=(RGet $row $ZH.Name); slot=$slot; type=$type
    wear_level=(To-Int (RGet $row $ZH.WearLevel) 0)
    atk=(To-Int (RGet $row $ZH.Atk) 0); def=(To-Int (RGet $row $ZH.Def) 0); spd=(To-Int (RGet $row $ZH.Spd) 0)
    hp=(To-Int (RGet $row $ZH.HP) 0); mp=(To-Int (RGet $row $ZH.MP) 0)
    crit=(To-Int (RGet $row $ZH.Crit) 0); tough=(To-Int (RGet $row $ZH.Tough) 0)
    hit=(To-Int (RGet $row $ZH.Hit) 0); dodge=(To-Int (RGet $row $ZH.Dodge) 0)
    price=(To-Int (RGet $row $ZH.Price) 0); quality=(To-Int (RGet $row $ZH.Quality) 1); cat='gear'; desc=@()
  }
}
Write-JsonFile (Join-Path $OutDir 'gear.json') @{ gear = $gear }

# items + books
$itemData = Read-SheetRows (Sheet $ZH.SheetItem) @('id')
$items = @{}; $books = @()
foreach ($row in $itemData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $iid = RGet $row 'id'; if ($iid -eq '') { continue }
  $cat = RGet $row $ZH.Cat
  $descRaw = RGet $row $ZH.Explain
  $desc = @(); if ($descRaw -ne '') { $desc = @($descRaw) }
  if ($cat -eq 'book') {
    $skillId = $iid; if ($skillId.StartsWith('book_')) { $skillId = $skillId.Substring(5) }
    $grade = 1; foreach ($sk in $skills) { if ($sk.id -eq $skillId) { $grade = [int]$sk.grade; break } }
    $quality = To-Int (RGet $row $ZH.Quality) 0; if ($quality -le 0) { $quality = [Math]::Min(5, $grade + 1) }
    $books += ,@{ id=$iid; skill=$skillId; name=(RGet $row $ZH.Name); cat='book'; price=(To-Int (RGet $row $ZH.Price) 0); quality=$quality; grade=$grade; desc=$desc }
  } else {
    $items[$iid] = @{ id=$iid; name=(RGet $row $ZH.Name); price=(To-Int (RGet $row $ZH.Price) 0); heal=(To-Int (RGet $row $ZH.HealHP) 0); mp_heal=(To-Int (RGet $row $ZH.HealMP) 0); cat=$cat; quality=(To-Int (RGet $row $ZH.Quality) 1); desc=$desc }
  }
}
Write-JsonFile (Join-Path $OutDir 'items.json') @{ items = $items; skill_books = $books }

# shops
$shopData = Read-SheetRows (Sheet $ZH.SheetShop) @($ZH.Shop)
$shopGroups = @{}
foreach ($row in $shopData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $kind = RGet $row $ZH.Shop; $itemId = RGet $row $ZH.ItemId
  if ($kind -eq '' -or $itemId -eq '') { continue }
  $mapId = RGet $row $ZH.ShopMap; if ($mapId -eq '') { $mapId = 'town' }
  $unlock = RGet $row $ZH.ShopUnlock
  $key = "$mapId|$kind|$unlock"
  if (-not $shopGroups.ContainsKey($key)) { $shopGroups[$key] = @{ kind=$kind; map=$mapId; unlock=$unlock; stock=(New-Object System.Collections.ArrayList) } }
  [void]$shopGroups[$key].stock.Add($itemId)
}
$shopList = @(); foreach ($k in $shopGroups.Keys) { $g = $shopGroups[$k]; $shopList += ,@{ kind=$g.kind; map=$g.map; unlock=$g.unlock; stock=@($g.stock) } }
Write-JsonFile (Join-Path $OutDir 'shops.json') @{ shops = $shopList }

# traits
$trData = Read-SheetRows (Sheet $ZH.SheetTrait) @('id')
$traits = @()
foreach ($row in $trData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $traits += ,@{ id=$id; name=(RGet $row $ZH.Trait); atk=(To-Float (RGet $row $ZH.Atk) 1.0); def=(To-Float (RGet $row $ZH.Def) 1.0); crit=(To-Float (RGet $row $ZH.Crit) 1.0); tough=(To-Float (RGet $row $ZH.Tough) 1.0); hp=(To-Float (RGet $row 'HP') 1.0); mp=(To-Float (RGet $row 'MP') 1.0) }
}
Write-JsonFile (Join-Path $OutDir 'traits.json') @{ traits = $traits }

# races
$raceData = Read-SheetRows (Sheet $ZH.SheetRace) @('id')
$races = @(); $raceNameToId = @{}
foreach ($row in $raceData.rows) {
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $nm = RGet $row $ZH.Name
  $races += ,@{ id=$id; name=$nm }
  $raceNameToId[$nm] = $id
}
Write-JsonFile (Join-Path $OutDir 'races.json') @{ races = $races }

$riData = Read-SheetRows (Sheet $ZH.SheetRaceItem) @('id')
$raceItems = @()
foreach ($row in $riData.rows) {
  if (-not (Is-Connected $row)) { continue }
  if ((RGet $row $ZH.ItemId) -eq '') { continue }
  $raceItems += ,@{ id=(RGet $row 'id'); item_id=(RGet $row $ZH.ItemId); race_id=(RGet $row $ZH.RaceId); effect=(RGet $row $ZH.Effect); param=(RGet $row $ZH.Param); message=(RGet $row $ZH.Tip) }
}
Write-JsonFile (Join-Path $OutDir 'race_items.json') @{ race_items = $raceItems; race_name_to_id = $raceNameToId }

function Is-Yes($v) { return (([string]$v).Trim() -eq $ZH.Yes) }

# story flags
$flagData = Read-SheetRows (Sheet $ZH.SheetStoryFlag) @('id')
$storyFlags = @()
foreach ($row in $flagData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $note = RGet $row $ZH.Explain; if ($note -eq '') { $note = RGet $row $ZH.Note }
  $storyFlags += ,@{ id=$id; name=(RGet $row $ZH.Name); default=(To-Int (RGet $row $ZH.DefaultVal) 0); note=$note }
}
Write-JsonFile (Join-Path $OutDir 'story_flags.json') @{ flags = $storyFlags }

# quests
$questData = Read-SheetRows (Sheet $ZH.SheetQuest) @('id')
$quests = @()
foreach ($row in $questData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $quests += ,@{
    id=$id; type=$(if ((RGet $row $ZH.TypeCol) -ne '') { RGet $row $ZH.TypeCol } else { 'side' })
    name_key=(RGet $row $ZH.NameKey); desc_key=(RGet $row $ZH.DescKey)
    abandonable=(Is-Yes (RGet $row $ZH.Abandon)); auto_start=(Is-Yes (RGet $row $ZH.AutoStart))
    reward_gold=(To-Int (RGet $row $ZH.RewardGold) 0)
    reward_exp=(To-Int (RGet $row $ZH.RewardExp) 0)
    reward_items=(RGet $row $ZH.RewardItems)
    note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'quests.json') @{ quests = $quests }

# quest objectives
$objData = Read-SheetRows (Sheet $ZH.SheetQuestObj) @('id')
$questObjectives = @()
foreach ($row in $objData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $questObjectives += ,@{
    id=$id; quest_id=(RGet $row $ZH.QuestId); order=(To-Int (RGet $row $ZH.Order) 1)
    type=(RGet $row $ZH.TypeCol); params=(RGet $row $ZH.Param); guide_key=(RGet $row $ZH.GuideKey)
    note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'quest_objectives.json') @{ objectives = $questObjectives }

# npcs: id + 名字. Placement stays on the map.
$npcData = Read-SheetRows (Sheet $ZH.SheetNpc) @('id')
$npcs = @()
foreach ($row in $npcData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $npcs += ,@{ id=$id; name=(RGet $row $ZH.NpcName) }
}
Write-JsonFile (Join-Path $OutDir 'npcs.json') @{ npcs = $npcs }

# dialogs
$dlgData = Read-SheetRows (Sheet $ZH.SheetDialog) @('id')
$dialogs = @()
foreach ($row in $dlgData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $dialogs += ,@{
    id=$id; text_key=$(if ((RGet $row $ZH.TextKey) -ne '') { RGet $row $ZH.TextKey } else { $id })
    speaker=(RGet $row $ZH.Speaker); expr=(To-Int (RGet $row $ZH.Expr) 0)
    next=(RGet $row $ZH.NextNode); end_event=(RGet $row $ZH.EndEvent)
    note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'dialogs.json') @{ dialogs = $dialogs }

# dialog choices
$chData = Read-SheetRows (Sheet $ZH.SheetDialogChoice) @('id')
$dialogChoices = @()
foreach ($row in $chData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $dialogChoices += ,@{
    id=$id; dialog_id=(RGet $row $ZH.DialogId); order=(To-Int (RGet $row $ZH.Order) 1)
    text_key=(RGet $row $ZH.TextKey); condition=(RGet $row $ZH.Cond)
    jump=(RGet $row $ZH.JumpId); after_event=(RGet $row $ZH.AfterEvent)
  }
}
Write-JsonFile (Join-Path $OutDir 'dialog_choices.json') @{ choices = $dialogChoices }

# events
$evData = Read-SheetRows (Sheet $ZH.SheetEvent) @('id')
$events = @()
foreach ($row in $evData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $id = RGet $row 'id'; if ($id -eq '') { continue }
  $mode = RGet $row $ZH.Mode; if ($mode -eq '') { $mode = 'once' }
  $events += ,@{
    id=$id; trigger=(RGet $row $ZH.Trigger); trigger_arg=(RGet $row $ZH.TriggerArg)
    condition=(RGet $row $ZH.Cond); actions=(RGet $row $ZH.Action); mode=$mode
    note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'events.json') @{ events = $events }

# synthesis recipes. Hidden rows contain the material token "any".
$Mat = Z 0x6750,0x6599
$QtyCol = Z 0x6570,0x91CF
$ProbCol = Z 0x6982,0x7387
$OutCol = Z 0x4EA7,0x51FA
$SpecCol = Z 0x7279,0x6B8A
$craftData = Read-SheetRows (Sheet (Z 0x5408,0x6210)) @('id')
$craftRecipes = @()
$craftSeen = @{}
foreach ($row in $craftData.rows) {
  if (-not (Is-Connected $row)) { continue }
  $cid = RGet $row 'id'
  if ($cid -eq '') { continue }
  if ($craftSeen.ContainsKey($cid)) { throw "craft duplicate id: $cid" }
  $craftSeen[$cid] = $true
  $slots = @()
  $usedMat = @{}
  $gap = $false
  for ($i = 1; $i -le 3; $i++) {
    $mid = (RGet $row ($Mat + [string]$i)).Trim()
    if ($mid -eq '') { $gap = $true; continue }
    if ($gap) { throw "craft material hole: $cid slot $i" }
    $isAny = ($mid -ceq 'any')
    if (-not $isAny) {
      if ($usedMat.ContainsKey($mid)) { throw "craft duplicate material: $cid $mid" }
      $usedMat[$mid] = $true
      if (-not $items.ContainsKey($mid)) { throw "craft ingredient missing: $cid $mid" }
      $icat = [string]$items[$mid].cat
      if ($icat -ne 'mat' -and $icat -ne 'use') { throw "craft ingredient not mat/use: $cid $mid $icat" }
    }
    $qc = RGet $row ($QtyCol + [string]$i)
    $q = 1
    if ($qc -ne '') { $q = To-Int $qc 0 }
    if ($q -lt 1) { throw "craft bad count: $cid slot $i" }
    $slots += ,@{ id=$mid; count=$q }
  }
  if ($slots.Count -lt 1) { throw "craft has no materials: $cid" }
  $chanceRaw = RGet $row $ProbCol
  if ($chanceRaw -eq '') { throw "craft missing chance: $cid" }
  $chance = To-Int $chanceRaw -1
  if ($chance -lt 0 -or $chance -gt 100) { throw "craft chance out of range: $cid" }
  $outId = (RGet $row $OutCol).Trim()
  if ($outId -eq '') { throw "craft missing output: $cid" }
  $outOk = $items.ContainsKey($outId)
  if (-not $outOk) {
    foreach ($g in $gear) { if ($g.id -eq $outId) { $outOk = $true; break } }
  }
  if (-not $outOk) { throw "craft output missing: $cid $outId" }
  $hidden = $false
  foreach ($s in $slots) { if ($s.id -ceq 'any') { $hidden = $true } }
  $craftRecipes += ,@{
    id=$cid; slots=@($slots); chance=$chance; output=$outId
    special=(RGet $row $SpecCol); hidden=$hidden; note=(RGet $row $ZH.Note)
  }
}
Write-JsonFile (Join-Path $OutDir 'crafts.json') @{ recipes = $craftRecipes }

$wb.Close($false)

# texts from document workbook
$texts = @{ skills=@{}; items=@{}; gear=@{}; dialogs=@{}; scenes=@{}; battle=@{}; system=@{}; hints=@{}; quests=@{}; story_dialogs=@{} }
if (Test-Path $DocPath) {
  $dwb = $xl.Workbooks.Open($DocPath)
  function Read-TextSheet($ws, $bucketName) {
    if ($null -eq $ws) { return }
    $data = Read-SheetRows $ws @('id')
    $bucket = $texts[$bucketName]
    $added = 0
    foreach ($row in $data.rows) {
      if (-not (Is-Connected $row)) { continue }
      $tid = RGet $row 'id'; if ($tid -eq '') { continue }
      $line = RGet $row $ZH.Content
      if ($line -eq '') { $line = RGet $row $ZH.ContentAlt }
      if ($line -eq '') { continue }
      if (-not $bucket.ContainsKey($tid)) { $bucket[$tid] = New-Object System.Collections.ArrayList }
      [void]$bucket[$tid].Add($line); $added++
    }
    foreach ($k in @($bucket.Keys)) { $bucket[$k] = @($bucket[$k]) }
    Write-Host ("  texts/$bucketName [$($ws.Name)] lines=$added ids=$($bucket.Count)")
  }
  $skillDesc = (Z 0x6280,0x80FD,0x63CF,0x8FF0)
  $itemDesc = (Z 0x9053,0x5177,0x63CF,0x8FF0)
  $gearDesc = (Z 0x88C5,0x5907,0x63CF,0x8FF0)
  $dialog = (Z 0x89D2,0x8272,0x5BF9,0x8BDD)
  $scene = (Z 0x573A,0x666F,0x6587,0x672C)
  $battleT = (Z 0x6218,0x6597,0x6587,0x672C)
  $systemT = (Z 0x7CFB,0x7EDF,0x6587,0x672C)
  $hintT = (Z 0x754C,0x9762,0x63D0,0x793A)
  $questText = (Z 0x4EFB,0x52A1,0x6587,0x6848)
  $dialogText = (Z 0x5BF9,0x8BDD,0x6587,0x6848)
  foreach ($ws in @($dwb.Worksheets)) {
    $n = [string]$ws.Name
    if ($n -eq $skillDesc) { Read-TextSheet $ws 'skills' }
    elseif ($n -eq $itemDesc) { Read-TextSheet $ws 'items' }
    elseif ($n -eq $gearDesc) { Read-TextSheet $ws 'gear' }
    elseif ($n -eq $dialog) { Read-TextSheet $ws 'dialogs' }
    elseif ($n -eq $scene) { Read-TextSheet $ws 'scenes' }
    elseif ($n -eq $battleT) { Read-TextSheet $ws 'battle' }
    elseif ($n -eq $systemT) { Read-TextSheet $ws 'system' }
    elseif ($n -eq $hintT) { Read-TextSheet $ws 'hints' }
    elseif ($n -eq $questText) { Read-TextSheet $ws 'quests' }
    elseif ($n -eq $dialogText) { Read-TextSheet $ws 'story_dialogs' }
  }
  $dwb.Close($false)
}
Write-JsonFile (Join-Path $OutDir 'texts.json') $texts
Write-JsonFile (Join-Path $OutDir 'meta.json') @{ version=1; exported_at=(Get-Date).ToString('s'); source='data xlsx' }

$xl.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($xl) | Out-Null
[GC]::Collect(); [GC]::WaitForPendingFinalizers()
Write-Host "Export done -> $OutDir"
Get-ChildItem $OutDir | ForEach-Object { Write-Host ("  {0}  {1} bytes" -f $_.Name, $_.Length) }
