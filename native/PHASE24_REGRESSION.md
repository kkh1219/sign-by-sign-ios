# Phase 24 회귀 점검

기준: `IMPLEMENTATION_PLAN.md` Phase 24, `PRD_SRS.md` 8장 및 NFR-01~09. 자동화 결과는 XCTest/Swift Testing 결과 번들로 확인한다.

| 범위 | 자동화 근거 | 남은 실기기 점검 |
| --- | --- | --- |
| 학습 진입, 장수 선택, 스와이프, 설명, 복습, 재개 | `SignBySignLaunchUITests`의 홈·세션·설명·복습 테스트 | 작은/큰 iPhone에서 한 손 조작감 |
| 손동작 없는 전체 학습 | `testFullMustKnowSessionCanFinishWithButtonsOnly` | VoiceOver 켠 상태에서 버튼 순서와 포커스 이동 |
| 진행률의 VoiceOver 이름 | 큰 글씨 UI 테스트의 영어 이름, 일본어 실행 UI 테스트의 일본어 이름 | 실기기 음성 낭독 순서 |
| 큰 글씨와 작은 화면 | iPhone SE, 접근성 XXXL `testLargeTextCanStartAndAnswerWithoutSwiping` | 화면별 줄바꿈과 모달의 실제 가독성 |
| 밝음/어두움, 영어/일본어 | 테마·언어 UI 테스트, 디자인 시스템 대비 테스트, 21장 현지화/자산 검사 | 양 언어 원어민 검수와 실기기 색 대비 |
| 움직임 줄이기 | `SignThemeTests.testReducedMotionRemovesPressAndCardTransitionEffects` | iOS 설정을 켠 상태에서 전환 체감 |
| 오프라인 기본 21장 | 콘텐츠·설명·사진·오디오 로컬 자산 테스트 | 비행기 모드로 전체 세션 재생 |
| 카메라 권한 거부, AI 오류, 사진 취소 | `BeginCameraCaptureTests`, 촬영·분석 실패 UI 테스트 | 실물 카메라 권한 허용/거부/복구 |
| 저장 실패, 재실행 복구, 초기화 | 저장소·세션 테스트, 재실행 UI 테스트 | 저장 공간 부족 상황에서 기기 저장/재시도 |

현재 연결된 iPhone 실기기가 없어 오른쪽 항목은 출시 전 실기기 게이트로 남긴다. 시뮬레이터 테스트 통과를 실기기 검증으로 간주하지 않는다.
