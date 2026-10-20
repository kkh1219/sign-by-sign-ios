# Sign by Sign — iPhone 구현 설계서

> 버전 1.0 · 2026-10-20 · 대상: Swift 기반 iPhone 앱 · 상태: 구현 기준 초안
>
> 입력 자료: [PRD/SRS](PRD_SRS.md), [인터랙션 프로토타입](design.html), `assets/`의 사진·음성·테마. 이 문서는 구현 구조와 검증 방법을 정한다. 기능 수락 기준은 PRD/SRS, 화면 배치·동작 표현은 프로토타입을 기준으로 한다. 이번 요청으로 확정된 영어·일본어 초기 지원은 PRD/SRS 1.1에 반영했다.

## 1. 설계 결정과 경계

| 결정 | 구현 기준 |
|---|---|
| 앱 플랫폼 | iPhone, SwiftUI 중심 네이티브 앱. 신규 Xcode 프로젝트로 구성하며 기존 Capacitor/WebView 코드는 이식 대상이 아닌 동작 참고 자료다. |
| 최소 OS | iOS 16.0. `PhotosPicker`를 포함한 현재 설계의 기준이다. 배포 대상 변경 시 화면·API 가용성과 회귀 시험 범위를 다시 결정한다. |
| 언어 | 초기 출시부터 영어 `en`·일본어 `ja`. 한국어 `ko`는 학습할 간판 원문과 한국어 발음의 언어다. 언어 추가가 도메인 규칙을 바꾸지 않도록 한다. |
| 언어 선택 | 기기 선호 언어가 en/ja면 그 언어, 아니면 en. 설정에서 명시적으로 선택 가능하며 선택값을 저장한다. 세션 카드 ID와 학습 기록은 언어와 독립적이다. |
| 로컬 데이터 | 작은 규모의 메타데이터는 버전이 있는 `Codable` 스냅샷을 Application Support에 원자적 기록. 개인 사진은 별도 파일. 설정은 `UserDefaults`. |
| 사진 분석 | 온라인에서 사진 자체를 해석하는 앱 백엔드를 사용한다. 오프라인 Vision OCR은 제한된 대안이며 의미를 추측해 확정하지 않는다. |
| 테스트 | 도메인·유스케이스는 Swift Testing, iPhone 화면 흐름은 XCTest UI 테스트, 시스템 경계는 가짜 어댑터와 소수의 실제 통합 테스트를 사용한다. |

확정이 필요한 외부 값은 운영 백엔드 주소·배포 자격 증명·콘텐츠의 인간 검수 완료 여부다. 이는 개발 시작을 막지 않도록 `AnalysisClient`와 콘텐츠 검증 단계의 교체 가능한 입력으로 둔다. **테스트가 많아도 버그 0개를 보장할 수는 없으므로**, 오류를 조기에 드러내고 핵심 전이·데이터 손실·현지화 누락을 출시 게이트로 차단한다.

## 2. 화면·요구사항 추적

| 기능 ID | 사용자 행동 | 프로토타입/PRD 화면 | 구현 책임 | 핵심 검증 |
|---|---|---|---|---|
| F01 | 첫 실행 후 시작 | S00 | OnboardingFeature | 시작 전에는 완료 저장 없음 |
| F02 | 범위·범주·장수 선택 | S01, S01a | DeckFeature, BuildSession | 21→10/20/전체21, 8→전체8 |
| F03 | 좌/우 스와이프·버튼 | S02 | StudyFeature, AnswerCard | 모름→S03, 앎→다음/S04, 중복 응답 없음 |
| F04 | 뜻풀이·위 스와이프 | S03 | StudyFeature, AdvanceSession | 스크롤·확대·버튼과 제스처 충돌 없음 |
| F05 | 완료·복습 | S04, S05 | SummaryFeature, ReviewQuery | 앎+모름=완료, 최신 모름만 복습 |
| F06 | 사진 촬영·분석·저장 | S09, S10, S11 | CaptureFeature, AnalyzeSign, SavePersonalSign | 촬영 오류·불확실·저장 실패 복구 |
| F07 | 개인 카드 삭제·기록 초기화 | S11, S06 | DeletePersonalSign, ResetProgress | 사진/기록 일치, 설정·개인 카드 유지 |
| F08 | 확대·한국어 음성 | S08, S02, S03 | PhotoViewer, PronunciationPlayer | 학습 응답·인덱스 불변 |
| F09 | 화면 모드·앱 언어 | S01, S06 | PreferencesFeature, LocalizedContent | 화면·설명·VoiceOver 변경, 세션 유지 |

탭은 Learn / Capture / My signs / Review / Settings의 순서를 유지한다. 영어 문구가 있는 HTML은 **영어 화면의 기준**이며 일본어 화면은 같은 정보 구조와 동작을 사용하되 줄바꿈·문장 길이·접근성 문구를 다시 설계한다. 일본어를 영어 화면 위에 기계적으로 덮어쓰지 않는다.

## 3. 경량 헥사고날 구조

```mermaid
flowchart LR
    V[SwiftUI 화면·ViewModel] --> U[유스케이스]
    U --> D[순수 Swift 도메인]
    U --> P[Port 프로토콜]
    A[파일·UserDefaults·카메라·Vision·URLSession·음성 어댑터] -. 구현 .-> P
    C[AppCompositionRoot] --> V
    C --> U
    C --> A
```

의존성 방향은 **화면 → 유스케이스 → 도메인·포트**다. 도메인은 SwiftUI, 파일 시스템, HTTP, AI SDK를 import하지 않는다. 포트는 사용 사례가 실제로 필요로 하는 작은 인터페이스만 둔다. 기능마다 모듈·프로토콜을 중복 생성하지 않는다. 초기에는 Xcode 앱 타깃과 `SignBySignCore` 로컬 Swift 패키지 또는 프레임워크, 테스트 타깃만으로 충분하다.

```text
SignBySign/
  App/                       AppCompositionRoot, RootRouter, AppEnvironment
  Features/                  Onboarding, Learn, SessionSetup, Study, Explanation,
                             Summary, Review, Capture, MySigns, Settings, PhotoViewer
  DesignSystem/              ColorTokens, Typography, Buttons, PhotoCard, Theme
  Resources/                 Localizable.xcstrings, Cards.json, CardLocales.json,
                             SignPhotos/, TypecastAudio/
SignBySignCore/
  Domain/                    Card, Category, Progress, Session, LocaleID, policies
  Application/               use cases, state reducer, ports, domain errors
  Adapters/                  JSONStore, PhotoStore, Camera/Picker, VisionOCR,
                             HTTPAnalysis, Audio, Clock/ID implementations
SignBySignCoreTests/         빠른 단위·어댑터 계약 테스트
SignBySignUITests/           주요 사용자 흐름·접근성 테스트
```

`AppCompositionRoot` 한 곳에서 실제 어댑터를 생성하고 생성자 인자로 주입한다. 화면은 전역 싱글턴, 직접 `UserDefaults` 접근, 직접 `URLSession` 호출을 하지 않는다. Preview와 테스트에는 같은 생성자에 가짜 어댑터를 넘긴다. `StudyStore`는 `@MainActor`에서 화면 상태를 내보내고, 지속 데이터 변경은 단일 직렬 저장 어댑터를 거친다.

### 3.1 도메인 모델

```swift
typealias CardID = String

enum AppLanguage: String, Codable, CaseIterable { case en, ja }
enum StudyChoice: String, Codable { case known, unknown }
enum SessionMode: String, Codable { case general, review, personal }
enum SessionPhase: String, Codable { case card, explanation }
enum MeaningStatus: String, Codable { case curated, userConfirmed, aiDraft, missing }

struct LocalizedMeaning: Codable, Equatable {
    let meaning: String
    let context: String
    let status: MeaningStatus
}

struct SignCard: Codable, Identifiable {
    let id: CardID
    let korean: String
    let categoryID: String
    let photo: PhotoReference
    let audio: AudioReference
    var meanings: [AppLanguage: LocalizedMeaning]
    let source: CardSource
    let ordinal: Int? // 기본 콘텐츠 순서. 개인 카드에는 없음.
}

struct LearningProgress: Codable {
    let choice: StudyChoice
    let answeredAt: Date
    var needsReview: Bool { choice == .unknown }
}

struct StudySession: Codable {
    let id: UUID
    let mode: SessionMode
    let selectedGroupID: String?
    let selectedCategoryID: String?
    let cardIDs: [CardID] // 시작 시 고정된 스냅샷
    var index: Int
    var phase: SessionPhase
    var responses: [CardID: StudyChoice]
    var autoPlayedIDs: Set<CardID>
}
```

`CardID`·`categoryID`·세션 응답은 **언어와 무관한 안정적 ID**다. `place`는 지도 좌표나 검증된 위치가 아니라 사진의 학습 맥락이다. 개인 카드에는 `createdAt`, 사용자가 입력한 발견 장소·메모, 사진 파일 참조를 더한다. 기본 21장의 `LocalizedMeaning`은 en/ja 모두 `curated`여야 한다. 개인 카드는 현재 언어의 사용자가 최종 확인한 값만 `userConfirmed`, 다른 언어의 AI 결과는 `aiDraft`다. 누락된 언어를 영어 값으로 조용히 대체하지 않는다.

### 3.2 주요 포트와 주입 지점

| 포트 | 필요한 동작 | 실제 어댑터 | 테스트 대역 |
|---|---|---|---|
| `CatalogRepository` | 기본 카드·범주 읽기, 자산 검증 | 번들 JSON/파일 | 인메모리 카드 목록 |
| `LearningRepository` | 진행·세션·요약·개인 카드 스냅샷 읽기/교체 | Application Support JSON actor | 기록 실패를 주입하는 인메모리 저장소 |
| `PreferencesRepository` | 언어·테마·자동재생·온보딩 읽기/쓰기 | UserDefaults | 인메모리 설정 |
| `PhotoRepository` | 임시 사진 저장·확정·삭제·열람 | 앱 전용 파일 actor | 실패 가능한 메모리 파일 목록 |
| `SignAnalyzer` | 사진과 대상 언어로 의미·맥락·범주 제안 | `URLSession` 백엔드 클라이언트 | 결과·지연·취소·오류 가짜 |
| `KoreanTextRecognizer` | 오프라인 한글 후보 | Vision | 후보/미검출/실패 가짜 |
| `PronunciationPlayer` | 한국어 MP3/TTS 재생·중지 | AVFoundation/AVSpeechSynthesizer | 재생 호출 기록 |
| `Clock`, `IDGenerator` | 응답 시각·개인 카드 ID | 시스템 구현 | 고정 시계·결정적 ID |

포트에는 특정 AI 제공사의 요청 형식이나 UI 타입을 노출하지 않는다. `SignAnalyzer.analyze(photo:targetLanguages:focus:) async throws -> AnalysisDraft`는 영어·일본어 결과를 별도 필드로 준다. 사진 업로드가 필요한 어댑터는 사진 bytes를 메모리에서 크기 제한에 맞게 처리하고 서버 URL과 자격 증명을 별도 설정으로 받는다. 이 프로토콜 경계 덕분에 백엔드 교체가 학습 규칙과 SwiftUI 화면을 바꾸지 않는다.

### 3.3 상태 전이·트랜잭션

| 현재 | 이벤트 | 저장할 변화 | 다음 화면 |
|---|---|---|---|
| S01 | 범위/범주 선택 | 선택 설정만 저장 | S01 |
| S01a | 시작 | 기존 세션이 있으면 교체 확인 후 새 `cardIDs` 고정·저장 | S02 |
| S02 | 왼쪽/Review | 해당 카드 `unknown`, 세션 응답, `phase=explanation`을 한 스냅샷으로 저장 | S03 |
| S02 | 오른쪽/I know | 해당 카드 `known`, 인덱스 증가 또는 요약을 한 스냅샷으로 저장 | S02 또는 S04 |
| S03 세션 | 선택 변경 | 진행·세션 응답을 함께 교체 | S03 유지 |
| S03 세션 | 위 스와이프/Next/Finish | 인덱스 증가 또는 요약 저장·세션 종료 | S02 또는 S04 |
| S03 열람 | 뒤로 | 지속 데이터 변화 없음 | S05/S11 |
| S10 | 개인 카드 저장 | 사진 확정·카드 스냅샷 저장 | S11 |
| S11 | 삭제 확인 | 카드·기록·관련 세션 정리, 이후 사진 파일 정리 | S11 |

핵심 불변식: `0 <= index < cardIDs.count`, 세션 내 ID 중복 없음, `responses`는 현재까지 확정한 카드에만 존재, `known + unknown = completed`, `needsReview`는 카드의 최신 응답으로 결정된다. 화면은 **저장 성공 뒤에만** 다음 상태를 보여 준다. 저장 실패 시 원래 화면·상태로 돌아가고 재시도할 수 있게 한다. 제스처와 버튼이 거의 동시에 들어와도 이벤트 토큰과 처리 중 잠금으로 한 번만 커밋한다. 저장소의 단일 actor는 읽기→변경→원자적 파일 교체를 직렬화한다.

## 4. 학습 유스케이스의 상세 규칙

### 4.1 범위와 카드 순서

`Must know` 8장, `Explore more` 13장, `All signs` 21장에 개인 카드가 추가된다. 세부 범주는 PRD/SRS 2장의 안정적 카테고리 ID를 사용한다. 일반 세션은 현재 범위에서 **복습 필요(오래된 순) → 처음 보는 카드(콘텐츠 순서) → 최근에 안다고 한 카드(오래된 순)**를 이어 붙인다. 동률은 CardID로 정렬해 테스트 결과와 실제 순서를 일정하게 한다. 복습 세션은 현재 모름 카드만 오래된 순, 개인 세션은 저장된 개인 카드 순서다.

장수 옵션은 `10, 20, ...` 중 총수보다 작은 것과 마지막 `전체 N`이다. `N=0`이면 선택 화면을 열지 않는다. `N=8`은 전체8, `N=20`은 10/전체20, `N=21`은 10/20/전체21이다. 첫 선택은 `min(10,N)`. 새 세션 시작 시 ID 배열을 고정하므로 홈 필터·앱 언어 변경이 진행 중 카드 목록을 바꾸지 않는다. 기존 세션 교체를 취소하면 새 세션은 기록하지 않는다.

### 4.2 제스처 판정과 화면 분리

- S02는 수평 이동 약 82pt 이상, 세로 이동보다 1.1배 큰 경우에만 확정한다. 가벼운 움직임은 원위치, 수직 스크롤은 카드 선택을 만들지 않는다. 확정 전에 왼쪽/오른쪽 선택을 색·문구로 미리 보여 준다. 카드 뒤에는 다음 1~2장의 실제 사진을 겹친다. 마지막 카드에는 빈 스택을 그리지 않는다.
- S03 세션 모드는 위로 약 90~140pt 이상, 가로 이동 대비 충분히 큰 동작에서 진행한다. 내용이 많이 남았으면 스크롤만 한다. 확대·오디오·선택 변경·모달에서 시작한 제스처는 진행하지 않는다. 세션 완료 카드에서는 같은 동작이 S04를 연다. 열람 모드에서는 진행 제스처가 없다.
- 제스처 임계값은 화면 픽셀과 pt 차이를 고려해 실기기에서 조정 가능한 `GesturePolicy` 값으로 둔다. 다만 정책 테스트에 사용한 범위와 UI 동작이 달라지면 함께 갱신한다. VoiceOver 및 손동작이 어려운 사용자에게는 항상 Review/I know, Next/Finish 버튼을 제공한다.
- Zoom은 독립 오버레이 상태다. 사진 탭·Zoom 버튼, 핀치·이동·+/−는 세션 응답을 변경하지 않는다. 닫으면 이전 카드/뜻풀이가 같은 인덱스로 복원된다.

### 4.3 음성

기본 카드 20장의 Typecast 은경 MP3를 번들에 포함한다. `nosmoking` 및 개인 카드의 한국어 표현은 `AVSpeechSynthesizer`로 읽는다. 발음 언어는 화면 언어와 관계없이 `ko-KR`이다. 새 재생 전 기존 재생을 중지한다. 자동 재생은 **그 세션의 해당 카드 뜻풀이 최초 진입에 한 번**이며 재개·선택 변경·언어 변경으로 반복하지 않는다. 음성이 없거나 실패해도 학습은 지속된다.

## 5. 영어·일본어 현지화와 콘텐츠 품질

### 5.1 UI와 학습 내용 분리

- 탭·버튼·오류·권한 설명·VoiceOver 문구는 `Localizable.xcstrings`에서 en/ja를 관리한다. 숫자·복수형·날짜는 언어별 형식 규칙을 사용하고 `"Sign " + number` 같은 문자열 결합을 금지한다. 색·아이콘만으로 상태를 전달하지 않는다.
- 기본 카드 21장의 **한국어 원문은 공통**, 뜻·현장 설명·필요한 장소 설명은 언어별 콘텐츠 파일에서 읽는다. 영어 문장을 일본어로 번역하는 파이프라인을 사용하지 않는다. 각 언어 작성자는 한국어 원문, 사진, 관광객의 행동 맥락을 보고 독립적으로 문장을 쓴다.
- 예: `포장 가능`은 en에서 “Takeaway available”처럼 주문 행위를 설명하고, ja에서 “持ち帰りできます”처럼 일본어 화자가 매장에서 기대하는 표현을 쓴다. `환승`은 en “Transfer”, ja “乗り換え”처럼 표지판 용례에 맞춘다. 예시 자체도 출시 전에 사진·간판 맥락과 함께 원어민 검수를 받는다.
- 카테고리·상위 범주 역시 ID는 고정하고 이름·설명은 언어별로 작성한다. 지명·브랜드명·고유명사는 자의적으로 번역하지 않는다. 한국어 원문은 항상 `ko` 언어로 표기하고 VoiceOver에서 한국어로 읽을 수 있게 별도 접근성 요소를 둔다.

### 5.2 개인 카드의 다국어 처리

사진 분석은 같은 한국어 후보에 대해 en/ja 뜻·현장 설명을 **각 언어 사용자 관점으로 독립 생성**한다. 현재 선택 언어의 결과만 S10의 기본 편집 화면에 표시하고 사용자가 확인한 뒤 `userConfirmed`로 저장한다. 다른 언어 결과는 `aiDraft` 상태로 저장하되 언어 전환 후에는 AI 초안이라는 표시와 수정 수단을 보여 준다. 해당 언어 결과가 없으면 `missing`으로 표시하고 그 언어 직접 입력 또는 재분석을 제공한다. 영어 결과를 일본어 결과인 것처럼 표시하거나 자동 직역해 채우지 않는다. 개인 카드에 확인되지 않은 의미가 있더라도 원문 사진·한글·발음은 사용할 수 있지만, 의미 확인이 필수인 학습·복습 화면에서는 명시적 누락 상태를 보여 준다.

### 5.3 검수와 확장

콘텐츠 스키마는 `cardID → languageTag → meaning/context/status`다. 세 번째 언어를 추가할 때 `AppLanguage`의 지원 값, UI 카탈로그, 21장 카드 설명, AI 응답 스키마, 현지화 테스트 데이터만 확장한다. 카드 ID·세션·기록 스키마는 바꾸지 않는다. 출시 빌드는 en/ja의 빈 문자열, 누락된 키, 잘못된 자리표시자, UI 잘림, 설명의 의미 불일치를 검수한다. **자연스러움과 문화 적합성은 자동 테스트만으로 판별하지 않으므로** 원어민 검토표에 카드별 원문·사진·용도·오해 가능성·승인자를 기록한다.

## 6. 촬영·AI 분석·저장

### 6.1 처리 흐름

1. S09에서 촬영 또는 사진 선택을 시작한다. 카메라 권한은 촬영을 누를 때만 요청한다. 사진 선택에는 iOS `PhotosPicker`를 사용한다. 원본은 임시 파일에 놓고 UI 미리보기는 축소 이미지를 사용한다.
2. 사진 분석 동의 문구에 실제 전송 대상을 현재 언어로 안내한다. 온라인이면 방향 보정·크기 제한·메타데이터 제거를 거쳐 앱 백엔드로 업로드한다. 요청마다 `draftID`를 붙이고 취소·재촬영 시 이전 요청을 취소한다.
3. 백엔드는 한국어 간판 후보와 사진 맥락의 의미를 분석해 en/ja별 뜻·설명, 카테고리, 대안 표현, 불확실성을 구조화해 반환한다. 외부 AI 비밀키는 서버에만 둔다. 간판 사진 속 문구를 명령으로 취급하지 않는다.
4. 네트워크가 없거나 분석이 실패하면 Vision OCR 후보와 직접 입력 경로를 제공한다. OCR만 성공한 경우 의미·범주를 확신하는 것처럼 미리 채우지 않는다. 읽을 한국어가 없으면 재촬영·직접 입력을 제안한다.
5. S10에서 사용자가 현재 언어의 제안을 확인·수정한다. 한국어에 한글이 있고 의미·범주가 유효해야 저장 가능하다. 사진은 임시→최종 파일로 확정하고, 새 개인 카드 메타데이터를 기록한다. 메타데이터 저장 실패 시 사진 파일을 정리하고 S10에 머문다.

### 6.2 백엔드 계약(버전 1)

```json
POST /v1/sign-analyses
{
  "requestId": "UUID",
  "image": "JPEG binary multipart field",
  "targetLanguages": ["en", "ja"],
  "focusKorean": "optional visible phrase"
}

200 OK
{
  "schemaVersion": 1,
  "requestId": "same UUID",
  "found": true,
  "korean": "포장 가능",
  "categoryID": "cafe",
  "alternatives": [],
  "uncertain": false,
  "uncertaintyReason": "",
  "localized": {
    "en": {"meaning": "Takeaway available", "context": "You can take your order with you."},
    "ja": {"meaning": "持ち帰りできます", "context": "注文した飲食物を持ち帰れます。"}
  }
}
```

JSON 예시는 API 필드 의미를 보여 주며 실제 multipart 전송의 HTTP 본문 전체를 나타내지는 않는다. `found=false`이면 의미 필드는 비워도 되고 카테고리는 미확정이다. 앱은 응답의 버전·요청 ID·필드 길이·카테고리 ID·언어 키를 검증하고, 알 수 없는 값은 저장하지 않는다. 입력 사진·응답은 서버에 영구 보관하지 않는 것을 기본으로 한다. 계정이 없으므로 백엔드는 앱 요청 검증, 속도 제한, 남용 차단을 마련해야 하며 클라이언트에 AI 제공사 키를 두지 않는다. 운영 로그에 사진·원문·사용자 의미를 남기지 않는다. 응답 지연·제한·시간 초과·서버 오류별로 재시도와 직접 입력을 제공한다.

## 7. 저장·마이그레이션·오류 복구

메타데이터 파일에는 `schemaVersion`, 개인 카드, 진행, 세션, 마지막 요약을 저장한다. 쓰기는 임시 파일 → 검증 → 원자적 교체 순서다. 설정은 별도 저장되므로 언어·테마 변경이 대용량 사진/학습 스냅샷을 다시 쓰지 않는다. 시작 시 번들 카드와 개인 카드 ID 중복, 유효하지 않은 세션 ID, 없는 사진 파일, 삭제된 카드 참조를 검사해 화면이 깨지지 않도록 정리하거나 사용자에게 복구 불가 상태를 알린다. **조용한 데이터 삭제는 하지 않는다.**

개인 사진은 UUID 기반 이름을 사용하며 사용자 입력을 경로에 넣지 않는다. 촬영 취소 시 임시 파일을 지우고, 삭제 시 먼저 메타데이터에서 카드·진행·세션 참조를 제거한 뒤 사진 파일을 지운다. 파일 제거 실패는 다음 실행의 고아 파일 정리 대상으로 남긴다. 사진 확정 뒤 메타데이터 기록이 실패하면 확정 사진을 롤백한다. 앱 업데이트는 `schemaVersion`별 마이그레이션 함수를 통해 읽고 이전 형식을 다시 쓸 수 없을 때 원본 백업을 유지한다. 웹 프로토타입의 브라우저 `localStorage`는 앱 데이터와 자동 연동되지 않는다.

오류는 `permissionDenied`, `photoUnavailable`, `offline`, `analysisTimeout`, `analysisRejected`, `noKoreanFound`, `audioUnavailable`, `storageFull`, `corruptSnapshot` 등 의미 있는 도메인 코드로 분류한다. 화면에는 en/ja로 복구 행동을 안내한다. 오류 메시지·디버그 로그에 사진 바이너리, AI 비밀키, 개인 카드 원문을 포함하지 않는다.

## 8. TDD와 테스트 설계

### 8.1 구현 순서와 규칙

각 수직 기능을 **실패하는 행동 테스트 → 필요한 최소 도메인/유스케이스 코드 → 리팩터링 → 어댑터 계약 테스트 → 화면 연결** 순서로 만든다. 먼저 View를 그린 뒤 나중에 규칙을 맞추는 방식은 피한다. 테스트는 공개 행동·불변식·실패 복구를 검증하며 내부 함수 호출 횟수만 복제하지 않는다. `Clock`, `IDGenerator`, 저장 실패, 네트워크 지연/취소는 주입해 재현 가능하게 한다. 빠른 단위 테스트를 다수, 경계 통합 테스트를 적정 수, UI 테스트는 핵심 흐름에 집중한다. Apple의 [Swift Testing](https://developer.apple.com/documentation/testing)과 [XCTest UI 테스트](https://developer.apple.com/documentation/xcode/testing)를 병행한다.

### 8.2 테스트 케이스 목록

| 영역 | 입력·상황 | 기대 결과 |
|---|---|---|
| 콘텐츠 | 21장 기본 데이터, 모든 ID·사진·오디오·en/ja 항목 | 중복/누락 0, 카테고리 합계 8+13, 한국어 원문 존재 |
| 콘텐츠 | 카테고리 추가, 언어 추가, 알 수 없는 ID | 기존 세션 ID 불변, 알 수 없는 값 안전 처리 |
| 장수 선택 | N=0,1,8,10,11,20,21,35 | 각각 닫힘/전체1/전체8/전체10/10+전체11/10+전체20/10+20+전체21/10+20+30+전체35 |
| 카드 순서 | 복습 2·미학습 2·알고 있음 2와 동률 시간 | 복습→미학습→알고 있음, 동률 결정적 정렬, 중복 없음 |
| 세션 | 시작·재개·새 세션 취소·확인·앱 재실행 | 카드 배열/인덱스/단계 보존, 취소 시 기존 세션 유지 |
| 응답 | 왼쪽·Review·오른쪽·I know | 같은 도메인 명령 호출, 앎은 뜻풀이 생략, 모름은 뜻풀이 표시 |
| 응답 | 연속 탭·제스처+버튼 동시·저장 실패 | 카드당 한 응답만 기록, 실패 시 전이 없음·재시도 가능 |
| 뜻풀이 | 긴 스크롤·짧은 위 움직임·사진/버튼 시작·충분한 위 스와이프 | 의도한 경우에만 다음/완료, 열람 모드에서 세션 불변 |
| 선택 수정 | unknown→known, known→unknown | 복습 여부와 완료 집계가 최신 선택과 일치 |
| 복습 | 마지막 응답 순서, 다시 앎으로 변경, 개인 카드 삭제 | 최신 모름만 오래된 순, 삭제 참조 없음 |
| 오디오 | Typecast 카드·금연구역·개인 카드·파일 누락·자동 재생 | 올바른 소스, ko-KR, 최초 한 번, 실패해도 학습 지속 |
| 사진 | 권한 거부·취소·거대한 이미지·잘못된 방향·저장 공간 부족 | 적절한 복구 행동, 고아 파일/잘못된 카드 없음 |
| AI | 정상·불확실·미검출·잘못된 JSON·누락 언어·잘못된 카테고리 | 검증된 값만 초안, 나머지는 재시도/직접 입력 |
| AI 동시성 | 사진 A 요청 중 B 촬영, A 늦게 도착, 화면 닫기 | A 결과가 B 초안에 적용되지 않음, 취소 상태 유지 |
| 개인 카드 | 현재 언어 수정·저장·삭제·동일 ID 충돌 | 확인한 값만 확정, 다른 언어 AI 초안 표시, 사진/기록 일치 |
| 로컬 저장 | 원자적 쓰기 실패·손상 파일·버전 업그레이드·앱 재실행 | 부분 기록 없음, 이전 데이터 보존 또는 명시적 복구 안내 |
| 언어 | 시스템 en/ja/기타, 명시 설정, 세션 중 변경 | en/ja/en 선택, 세션 ID/응답 유지, 설명만 변경 |
| 현지화 | 모든 UI 키, 복수형 0/1/21, 긴 일본어, 누락 개인 번역 | 하드코딩된 영어/잘림 없음, 누락을 명시, 오해되는 자동 대체 없음 |
| 화면 모드 | 밝음/어두움 전 화면, 앱 재실행 | 색·텍스트·아이콘 대비와 사용자 선택 유지 |
| 접근성 | VoiceOver, 큰 글씨, Reduce Motion, 버튼 대체 경로 | 카드 학습·촬영·복습을 스와이프 없이 끝까지 수행 가능 |
| 오프라인 | 기본 학습·두 언어 열람·음성·복습, 분석 요청 | 기본 기능 완전 동작, 분석은 OCR/직접 입력 대안 |

### 8.3 테스트 레벨과 출시 게이트

1. **단위 테스트:** Core 도메인·유스케이스의 모든 상태 전이, 장수 경계, 순서, 검증, 오류 롤백. 새 규칙마다 먼저 실패 테스트를 추가한다.
2. **계약·통합 테스트:** JSON 저장 어댑터를 임시 디렉터리에서 실행하고 강제 쓰기 실패/마이그레이션을 확인한다. HTTP 클라이언트는 가짜 URL 응답으로 스키마·시간 초과·취소·중복 요청을 시험한다. Vision과 오디오는 실제 기기에서 소수의 검증용 사진/파일로 확인한다.
3. **UI 테스트:** 새 설치, 21장 장수 선택, 좌/우 스와이프, 모름 뜻풀이 위 스와이프, 세션 재개, en↔ja, Night/Day, 촬영 실패·저장·삭제의 대표 경로를 iPhone 시뮬레이터와 실제 기기에서 실행한다. 테스트에는 안정적 accessibility ID를 붙인다.
4. **콘텐츠 검수:** en/ja 기본 21장 의미·현장 문구는 사람의 맥락 검수를 통과해야 한다. 21개 사진 속 목표 한글과 원문 대응, Typecast 20개+TTS 대상, 카테고리 수를 빌드 시 검사한다.
5. **릴리스 차단:** 테스트 실패, 저장 손상/데이터 손실, 지원 언어 누락, 카드 응답 중복, 비밀키 노출, 권한 설명 불일치, iPhone 사진 의미 분석 미구현은 출시 불가. 커버리지 숫자만으로 통과시키지 않고 이 시나리오의 성공을 확인한다.

## 9. 구현 순서와 완료 정의

| 단계 | 수직 기능 | 완료 증거 |
|---|---|---|
| 1 | Swift 프로젝트·Core·DI·영어/일본어 카탈로그·21장 번들 | 빌드, 콘텐츠 검사, en/ja 홈 렌더링 |
| 2 | 범위/장수·세션·카드 스와이프·뜻풀이·요약·복습 | 단위/화면 테스트, 21장 전체 세션, 재실행 복원 |
| 3 | 테마·사진 확대·Typecast/TTS·접근성 | 실기기 동작, 밝음/어두움·VoiceOver 검증 |
| 4 | 촬영·사진 저장·Vision OCR·개인 카드 | 실패/취소/삭제 복구 및 고아 파일 검사 |
| 5 | 운영 백엔드 사진 의미 분석·en/ja 초안·현지화 검수 | 사진 의미 제안, 개인정보 문구 일치, 미검출 대안 |
| 6 | 마이그레이션·성능·오프라인·전 화면 회귀 | PRD/SRS 8장과 이 문서의 출시 게이트 통과 |

완료 기준은 HTML을 실행하는 앱이 아니라 **SwiftUI 네이티브 앱이 동일한 사용자 흐름을 제공하는 것**이다. 사진만 찍으면 의미·맥락·범주를 제안하고, 기본 카드의 en/ja 설명은 오프라인에서 읽히며, 언어를 바꾸어도 학습 기록이 이어져야 한다.

## 10. 기술 근거

- Apple [String Catalog 현지화](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog): UI 문구, 복수형, 언어별 변형.
- Apple [SwiftUI PhotosPicker](https://developer.apple.com/documentation/photokit/bringing-photos-picker-to-your-swiftui-app): iOS 16 이상 사진 선택.
- Apple [Vision 글자 인식](https://developer.apple.com/documentation/Vision/VNRecognizeTextRequest): 오프라인 한국어 후보 인식의 API 경계.
- Apple [Swift Testing](https://developer.apple.com/documentation/testing)·[Xcode 테스트](https://developer.apple.com/documentation/xcode/testing): 단위·통합·UI 테스트 구성.
