# 🛡️ 침해 사고 종합 포렌식 리포트 및 타임라인 (Incident Timeline)

* **사건 분류**: 원격 제어 도구(RAT) 다중 상주, 봇넷 편입 및 세션 탈취 복합 침해 사고

* **피해 시스템 사양**: AMD Ryzen 7 7840HS, NVIDIA GeForce RTX 4060 Laptop (16 코어 / 32GB RAM)

* **분석 기준 일시**: 2026-11-01 (KST)

* **작성 목적**: Gravity IDE / SIEM / 타임라인 분석 도구 기반 아티팩트(`*.evtx`, `*.log`, `$MFT`) 정밀 교차 검증

## 1. 위협 행위자 및 인프라 식별 정보 (IoC - Indicators of Compromise)

| 분류 | 세부 식별값 / 지표 | 비고 | 
| ----- | ----- | ----- | 
| **공격자 식별자** | `QuocAnYt`, `qann`, `ANN` | 베트남 계열 인물 추정, 관리자 계정 사칭 | 
| **C2 관리 노드 (Radmin)** | `120557391 / QUOCANYT-T1000` | Radmin VPN 상 공격자 통제 서버/마스터 노드 | 
| **공격자 사설망 (Radmin)** | `QuocAnYt-v` (Room Name) | 패스워드가 설정된 비공개 가상 사설망 | 
| **피해 PC 할당 가상 IP** | `26.153.68.172` (RID: `212069012`) | 피해 PC의 Radmin 고유 가상 IP 및 ID | 
| **공격자가 강제한 별칭** | `ANN 16-32 Ryzen 7 7840HS RTX 4060` | 사양 기반 봇넷 인벤토리 관리 태그 | 
| **Netbird 중계 릴레이** | `streamline-vl-icn-1.relay.netbird.io:443` | 인천/서울 소재 공식 Netbird Relay 인프라 | 
| **Netbird 로컬 Peer ID** | `tRCk3X1zLDd8s89ElkP40T7ZlZpfNRJlCn3K639ZWAM=` | 피해 기기 고유 암호화 공개키 | 
| **Netbird C2 Peer ID** | `yi0rS9T6qpyYavnMJn8s4Gg7iAL8Y1qbAgB+yKIdZXM=` | 공격자 제어측 노드 공개키 | 
| **식별된 악성 페이로드** | `Trojan:Python/Multiverze` | 인포스틸러 (브라우저 쿠키/비밀번호/토큰 탈취) | 
| **악용된 원격/가상 도구** | `Netbird`, `Radmin VPN`, `TightVNC`, `MeshAgent`, `RustDesk`, `RDPWrap`, `OpenSSH` | 다중 지속성(Persistence) 확보용 도구군 | 

## 2. 통합 사고 타임라인 (Chronological Timeline)

### \[Phase 1: 초기 침투 및 백도어 구성\] (01:10 \~ 01:38)

* **01:10 \~ 01:25 경**: 불법 크랙 게임 인스톨러(`RJ...`, 동인 게임 아카이브) 구동을 통해 트로이목마 드로퍼 실행.

* **01:26 \~ 01:35 경**:

  * `Trojan:Python/Multiverze` 악성 스크립트 실행 $\rightarrow$ Chrome/Edge 브라우저 로컬 저장소 스캔 및 쿠키/인증 세션(AWS 콘솔 등) 탈취.

  * 로컬 백도어 관리자 계정 `qann` 무단 생성 (비밀번호 미설정/취약 상태 악용).

  * RDP 활성화 및 서비스 변조 (`RDPWrap` 라이브러리 로드 추정).

* **01:34**: 대량의 악성 서비스 및 시스템 구성 변경으로 인한 VSS 스냅샷 자동 생성 (`C:\System Volume Information\{...}`, 약 39GB).

### \[Phase 2: Radmin VPN 구동 및 봇넷 편입\] (01:39 \~ 01:41)

* **01:39:38.068**: Radmin VPN 백그라운드 서비스 시작 (`Service version: 2.0.4899.9`).

* **01:39:38.354**: 가상 어댑터 드라이버(`ROOT\NET\0000`) 설치 및 활성화.

* **01:39:43.895**: Radmin 가상 IP 배정 (`26.153.68.172/fdfd::1a99:44ac`, RID: `#212069012`).

* **01:40:48.917**: 공격자 사설망 `QuocAnYt-v`에 패스워드 인증을 거쳐 가입 요청 전송 (`[req:5] Requested to join network`).

* **01:40:50.023**: 네트워크 참여 성공 (`You joined network 'QuocAnYt-v' as Member`).

* **01:40:55 \~ 01:40:58**: 동일 봇넷 망에 물려 있는 수십 대의 감염 노드들과 P2P TCP/UDP 연결 수립.

  * `DESKTOP-481HV54 (i5 14600K RTX 3050)`

  * `SERVER-4HWJZN82 (Ryzen 9 9950X RTX 5090)`

  * `MEDIA_ART (i7 14700F 2x Quadro RTX 4000)` 등 고사양 워크스테이션 다수 식별.

* **01:41:05.893**: 피해 PC 별칭 1차 변경 (`ANN 16-32 Ryzen 7 7840HS`).

* **01:41:15.848**: 피해 PC 별칭 2차 확정 (`ANN 16-32 Ryzen 7 7840HS RTX 4060`).

### \[Phase 3: Netbird 통신 및 원격 제어 유지\] (01:45 \~ 07:58)

* **01:45:44**: Netbird 에이전트 서비스 가동 및 국내 릴레이(`streamline-vl-icn-1.relay.netbird.io:443`) 접속.

* **01:46 \~ 07:29**:

  * Netbird 및 Radmin VPN 듀얼 터널을 유지하며 대외 C2와 하트비트 교환.

  * 외부 봇넷 망과의 일시적 세션 단절(`Error: 0x200002745`, `code:9`) 및 재연결 반복.

* **07:58:08**: Radmin VPN 서비스 재기동 (`IP: 26.153.68.172` 복구 및 피어 재결속).

### \[Phase 4: 마스터 노드 직접 접속 및 추가 유입\] (08:01 \~ 11:42)

* **08:01:38.696**: 공격자 핵심 통제 노드인 `120557391/'QUOCANYT-T1000'`이 피해 PC로 인바운드 연결 수립 (`via TcpRelay/incoming`).

* **08:05 \~ 09:40**: 기타 봇 노드(`MEDIA_ART`, `ㅤSurf`)와의 상호 데이터 교환 세션 형성.

* **10:45 \~ 11:42**: 봇넷 서버 연결 불안정 및 대규모 노드 재연결 루프 발생.

### \[Phase 5: 지속성 강화(Persistence) 및 RustDesk 백업 가동\] (16:21 \~ 16:45)

* **16:21 \~ 16:45**:

  * 기존 백도어 탐지/차단에 대비하여 오픈소스 원격 도구 **RustDesk** 백그라운드 배포.

  * `C:\Users\ANN\AppData\Roaming\RustDesk\log\tray\...` 경로에 실시간 세션 로그 생성.

  * VMware 가상 DHCP 브릿지 서비스(`vmnetdhcp.leases`) 구동을 통한 가상 인터페이스 격리 시도.

## 3. 침해 아티팩트 및 증거 수집 경로 (Evidence Artifacts)

Gravity IDE에서 로컬 디스크 덤프 또는 수집 폴더를 대조할 때 탐색해야 할 파일 경로 목록입니다:

```
[Windows Event Logs]
- %SystemRoot%\System32\Winevt\Logs\Security.evtx (EventID: 4624, 4625, 4720, 4728, 4672)
- %SystemRoot%\System32\Winevt\Logs\System.evtx (EventID: 7045 - 서비스 신규 설치)
- %SystemRoot%\System32\Winevt\Logs\Microsoft-Windows-TerminalServices-LocalSessionManager%4Operational.evtx
- %SystemRoot%\System32\Winevt\Logs\Microsoft-Windows-TerminalServices-RemoteConnectionManager%4Operational.evtx

[Application & RAT Logs]
- C:\Program Files\Radmin VPN\service.log (Radmin 노드 연결 및 룸 가입 기록)
- C:\ProgramData\NetBird\netbird.log (WireGuard 키 교환 및 중계 접속 기록)
- C:\Users\ANN\AppData\Roaming\RustDesk\log\ (RustDesk 원격 로그)
- %ProgramData%\Mesh Agent\ (MeshCentral 에이전트 로그)

[File System Artifacts]
- C:\System Volume Information\{...} (01:34 생성된 39GB VSS 스냅샷)
- C:\Users\ANN\ (공격자가 생성한 사용자 프로필 디렉터리)
- C:\Users\wyuann\Downloads\dasdsadas\... (악성 파일 유입 경로 추정)

```

## 4. 정밀 대조를 위한 필터링 룰 (Log Parsing / Yara Rules)

### A. Windows EventLog XPath 필터 (계정 생성 및 비인가 RDP 접속)

```
<!-- 신규 계정 생성(4720) 및 관리자 그룹 추가(4728) -->
<QueryList>
  <Query Id="0" Path="Security">
    <Select Path="Security">
      *[System[(EventID=4720 or EventID=4728 or EventID=7045)]] 
      and *[System[TimeCreated[@SystemTime &gt;= '2026-10-31T15:00:00Z']]]
    </Select>
  </Query>
</QueryList>

```

### B. PowerShell을 통한 Radmin/Netbird 서비스 설치 흔적 쿼리

```
Get-WinEvent -FilterHashtable @{LogName='System'; Id=7045} | Where-Object {
    $_.Properties[0].Value -match '(Radmin|Netbird|RustDesk|TightVNC|MeshAgent)'
} | Select-Object TimeCreated, @{N='ServiceName';E={$_.Properties[0].Value}}, @{N='ImagePath';E={$_.Properties[1].Value}}

```

### C. 파일 시스템 타임라인 대조 키워드

* `QuocAnYt`

* `26.153.68.172`

* `streamline-vl-icn-1.relay.netbird.io`

* `ANN 16-32 Ryzen 7 7840HS RTX 4060`