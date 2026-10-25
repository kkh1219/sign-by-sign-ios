# Sign by Sign iOS 시뮬레이터 QA 보고서

## 실행 환경과 범위

- 대상: `native/SignBySign` 최신 소스 빌드, iPhone 16 시뮬레이터, iOS 18.3.1. 앱을 시뮬레이터에 설치해 수동 조작했다.
- 지원 언어: 영어(`en`), 일본어(`ja`)
- 수동 확인: 온보딩, 홈, 필터, 촬영, 사진 선택, 양 언어의 기기 내 OCR·직접 입력, 개인 간판, 학습·재개·교체, 확대, 설명, 완료, 복습, 설정과 주요 확인창. 화면 증거 55장(영어 27장, 일본어 28장)을 저장했다.
- 자동 확인: 기존 XCTest UI 회귀 테스트와 콘텐츠 검사. 결과는 아래에 기록한다.
- 실제 카메라와 공개 분석 게이트웨이는 이 시뮬레이터에 제공되지 않아 성공 경로를 재현하지 못했다. 카메라 미지원 안내와 사진 선택 대체 경로는 확인했다. iOS 사진 선택기의 한국어 표시는 시뮬레이터의 시스템 언어이며 앱의 영어·일본어 번역 범위와 별개다.
- 영어 화면에서 사진 분석 버튼의 추가 수동 확인은 자동 승인 검토가 차단했다. 선택 사진이 앱 서비스와 OpenAI로 전송될 수 있는데 해당 사진·전송 대상에 대한 명시적 승인이 없다는 사유다. 우회하지 않았다. 일본어 화면에서 앞서 시도한 분석은 게이트웨이 주소가 빈 빌드이므로 `분석 불가` 상태를 표시했다.
- 양 언어에서 주요 화면의 실제 표시 문구를 읽고 직역투·맥락·줄바꿈을 확인했다. 241개 UI 문자열과 기본 카드 21장의 정적 검사는 통과했으나, 이 검토는 원어민 승인에 해당하지 않는다. 실제 카메라·AI 분석 성공 화면과 오류 복구 조합은 화면 촬영 및 버튼 실측에서 제외된다.

## 발견한 문제

| ID / 중요도 | 근거 스크린샷 | 설명 및 재현 | 고쳐야 할 대상 및 수정 방향 |
| --- | --- | --- | --- |
| QA-00 / 높음·출시 차단 | [일본어 분석 불가](screenshots/ja/21-analysis-unavailable.png) | 사진을 선택하고 AI 분석에 동의해 `この看板を解析する`를 누르면 항상 현재 분석 불가 안내가 나온다. 이번 빌드의 `Info.plist`에서 `SIGN_ANALYSIS_BASE_URL`이 비어 있으며, 프로젝트 출시 점검 기록에도 운영 게이트웨이가 없다고 적혀 있다. | 운영 HTTPS 게이트웨이를 배포하고 Xcode의 `SIGN_ANALYSIS_BASE_URL`을 `/v1/sign-analyses` 주소로 설정해 재빌드한다. 그 빌드에서 양 언어 사진 분석 성공·오류·재시도와 서버 스모크를 다시 검증한다. |
| QA-01 / 보통 | [영어 1장 설정](screenshots/en/10-one-sign-setup.png) | 개인 간판이 1장일 때 선택지가 `All 1 sign`으로 표시된다. 영어 단수 문장으로 부자연스럽다. | `native/SignBySign/Localizable.xcstrings`의 `sessionSetup.all.one`을 `The 1 sign`, `All available signs` 등 자연스러운 문구로 바꾸고 1장 화면을 다시 확인한다. |
| QA-02 / 보통 | [일본어 설정](screenshots/ja/01-settings.png) | 테마의 제목이 `画面の明るさ`로 표시된다. 조절 대상은 화면 밝기가 아니라 앱의 낮/밤 테마다. | 같은 문자열 파일의 `settings.theme`을 `表示モード` 또는 `外観`으로 현지화한다. |
| QA-03 / 보통 | [일본어 홈 겹침](screenshots/ja/05-home-scrolled-overlap.png) | 홈의 아래쪽 카테고리를 누르며 스크롤한 뒤 상단의 브랜드 행이 시계·Dynamic Island 영역과 겹친다. 현재 화면에서 반복 재현되었다. | `native/SignBySign/HomeView.swift`의 `ScrollView` 상단 안전 영역과 스크롤 시 헤더 표시 방식을 조정해 상태 표시줄과 겹치지 않게 한다. |
| QA-04 / 보통 | [영어 카메라 오류](screenshots/en/03-camera-unavailable.png), [일본어 카메라 오류](screenshots/ja/18-camera-unavailable.png) | 카메라 미지원 안내는 사진 선택을 권하지만, 오류 문구가 나타나면 `Choose from Photos`/`写真から選ぶ` 버튼은 첫 화면 아래로 밀려 보이지 않는다. | `native/SignBySign/CaptureView.swift`에서 이 오류의 대체 행동을 안내 바로 아래나 고정 버튼 영역에 노출한다. |
| QA-05 / 낮음 | [일본어 학습 결과](screenshots/ja/11-summary.png) | 복습 카드로 이동하는 버튼의 `保存した看板を復習`은 별도 `自分の看板`에 저장한 카드로도 읽힌다. 실제 이동 대상은 이번 학습에서 복습으로 표시한 카드다. | `Localizable.xcstrings`의 `summary.reviewSaved`를 `復習する看板を見る`처럼 이동 대상을 구체화한다. |
| QA-06 / 보통 | [영어 온보딩](screenshots/en/00-onboarding.png), [일본어 온보딩](screenshots/ja/00-onboarding.png) | 첫 화면 하단은 번역에 준비가 필요할 수 있다고 안내하지만, 현재 네이티브 앱에는 기기 내 번역 기능이 없다. 사진 분석은 별도 서버가 설정되고 사용자가 동의한 경우에만 동작한다. 기능 기대치를 잘못 만든다. | `Localizable.xcstrings`의 `onboarding.note`를 현재 제공되는 오프라인 학습·사진 분석 조건에 맞게 양 언어로 다시 작성한다. |
| QA-07 / 보통 | [기본 카드](screenshots/ja/26-checkin-card.png), [확대 사진](screenshots/ja/27-checkin-zoom.png) | 숙박 범위의 `체크인` 카드는 정상 크기 학습 화면에서 간판 문자가 화면 안의 아주 작은 부분만 차지한다. 확대 화면에서는 읽을 수 있지만, 사진만 보고 맞히는 기본 학습에서는 알아보기 어렵다. 기존 콘텐츠 검수 기록에도 이 사진이 교체 후보로 남아 있다. | `native/SignBySignCore/Sources/SignBySignContent/Resources/signs/checkin.jpg` 자산을 글자가 뚜렷한 근접 사진으로 교체하거나 학습 카드에서 간판 부분을 더 크게 보이도록 크롭한다. 교체 후 양 언어 카드와 확대 화면을 다시 확인한다. |

## 화면별 스크린샷

| 화면·상태 | 영어 | 일본어 |
| --- | --- | --- |
| 온보딩 | [보기](screenshots/en/00-onboarding.png) | [보기](screenshots/ja/00-onboarding.png) |
| 홈 | [보기](screenshots/en/01-home.png) | [보기](screenshots/ja/04-home.png) |
| 촬영 시작 | [보기](screenshots/en/02-capture.png) | [보기](screenshots/ja/17-capture.png) |
| 카메라 미지원 | [보기](screenshots/en/03-camera-unavailable.png) | [보기](screenshots/ja/18-camera-unavailable.png) |
| 사진 확인 | [보기](screenshots/en/04-photo-preview.png) | [보기](screenshots/ja/19-photo-preview.png) |
| AI 분석 불가·기기 내 OCR 대체 | 자동 승인 검토로 수동 실행 차단 | [보기](screenshots/ja/21-analysis-unavailable.png) |
| 문자 입력 | [OCR 초안](screenshots/en/05-ocr-draft.png), [후보 선택 후 편집](screenshots/en/26-ocr-draft-edited.png) | [직접 입력](screenshots/ja/20-manual-draft.png), [OCR 초안](screenshots/ja/24-ocr-draft.png) |
| 개인 간판 목록 | [보기](screenshots/en/06-my-signs.png) | [보기](screenshots/ja/14-my-signs.png) |
| 개인 간판 빈 목록 | [보기](screenshots/en/20-my-signs-empty.png) | [보기](screenshots/ja/22-my-signs-empty.png) |
| 개인 간판 상세 | [보기](screenshots/en/07-my-sign-detail.png) | [보기](screenshots/ja/15-my-sign-detail.png) |
| 개인 간판 수정 | [보기](screenshots/en/08-my-sign-edit.png) | [보기](screenshots/ja/16-my-sign-edit.png) |
| 삭제 확인 | [보기](screenshots/en/09-delete-confirm.png) | [보기](screenshots/ja/23-delete-confirm.png) |
| 1장 학습 설정 | [보기](screenshots/en/10-one-sign-setup.png) | [보기](screenshots/ja/07-one-sign-setup.png) |
| 일반 학습 설정 | [보기](screenshots/en/23-session-setup.png) | [보기](screenshots/ja/06-session-setup.png) |
| 진행 중 학습 교체 확인 | [보기](screenshots/en/24-replace-session-confirm.png) | [보기](screenshots/ja/25-replace-session-confirm.png) |
| 학습 카드 | [보기](screenshots/en/11-study-card.png) | [보기](screenshots/ja/08-study-card.png) |
| 체크인 카드 가독성 | 동일 사진 자산 사용 | [기본 카드](screenshots/ja/26-checkin-card.png), [확대](screenshots/ja/27-checkin-zoom.png) |
| 사진 확대 | [보기](screenshots/en/12-zoom.png) | [보기](screenshots/ja/09-zoom.png) |
| 뜻풀이 | [보기](screenshots/en/13-explanation.png) | [보기](screenshots/ja/10-explanation.png) |
| 학습 완료 | [복습 없음](screenshots/en/14-summary.png), [복습 있음](screenshots/en/25-summary-with-review.png) | [보기](screenshots/ja/11-summary.png) |
| 복습 목록 | [빈 목록](screenshots/en/15-review-empty.png), [1장 목록](screenshots/en/21-review-list.png) | [1장 목록](screenshots/ja/12-review-list.png) |
| 복습 상세 | [보기](screenshots/en/22-review-detail.png) | [보기](screenshots/ja/13-review-detail.png) |
| 설정 | [낮 모드](screenshots/en/16-settings.png), [밤 모드](screenshots/en/18-settings-night.png) | [보기](screenshots/ja/01-settings.png) |
| 개인정보 안내 | [보기](screenshots/en/17-privacy.png) | [보기](screenshots/ja/02-privacy.png) |
| 학습 기록 초기화 확인 | [보기](screenshots/en/19-reset-confirm.png) | [보기](screenshots/ja/03-reset-confirm.png) |

## 버튼 동작 확인

- 정상 확인: 탭 5개, 홈 범위 3개, 카테고리 9개, 연습 장수 1/10/20/전체, 뒤로·닫기, 사진 선택·폐기, 동의 없이 기기 내 OCR 실행·후보 선택, 직접 입력·카테고리 선택·저장, 개인 간판 수정·저장, 학습 응답 2개, 발음 버튼의 화면 상태 유지, 사진 확대·축소·재설정, 응답 변경, 결과 화면 이동, 복습 상세·연습 이동, 홈의 복습 바로가기·진행 중 학습 재개·새 연습 선택, 새 연습 교체 확인창의 두 선택지, 테마·언어·자동 발음 설정, 개인정보 안내 닫기, 삭제·기록 초기화 확인창의 취소. 학습 재개·교체는 영어와 일본어 화면에서 각각 실행해 목표 장수 변경을 확인했다.
- 삭제와 학습 기록 초기화의 최종 실행은 격리된 XCTest 앱 데이터에서 검증했다. 수동 QA 앱에서는 확인창의 취소까지 검증했다.
- 실기기 카메라 촬영과 공개 AI 분석 성공 경로는 미검증이다. 영어 사진 분석 버튼의 추가 수동 클릭도 자동 승인 검토에서 거부되었다.

## 자동 검사 결과

- `ValidateContent`: 영어·일본어 UI 문자열 241개, 기본 카드 21장, 사진 21장, MP3 20개, 영어·일본어 카드 콘텐츠 형식 검사 통과.
- XCTest UI 회귀 테스트: 27개 중 26개 통과. `testAnalysisFailureOffersOnDeviceReadingDirectEntryAndNewPhoto` 1개 실패. 간섭 없는 단독 재실행에서도 `SignBySignLaunchUITests.swift:488`에서 실패했다.
- 이 테스트는 AI 분석 실패 직후 OCR의 비동기 결과를 기다리지 않고 후보·실패 상태를 즉시 검사한다. 수동 재현에서 먼저 `capture.ocrProgress`가 나타났고, 이후 `capture.ocrCandidate`가 정상 표시되었다. 따라서 현재 증거로는 앱 기능 결함보다 **UI 테스트의 대기 조건 결함**이다. `native/SignBySignUITests/SignBySignLaunchUITests.swift`의 488행에서 진행 상태 종료와 최종 결과를 제한 시간 내 기다리도록 수정하는 방향이 적절하다. 이번 QA에서는 코드를 수정하지 않았다.
- 원본 결과: [전체 UI 테스트](ui-tests.xcresult), [실패 테스트 단독 재실행](ui-test-retry.xcresult).
