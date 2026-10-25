# 실사진 간판 분석 QA — 2026-10-25

## 범위

- 현재 Mac 로컬 데모의 `qwen3-vl:4b-instruct`와 `server/vision-analyzer.mjs`를 사용했다.
- 웹에 게시된 **실제 한국 가게 사진 12장**을 모델에 전달했다. 원본 사진은 앱이나 저장소에 추가하지 않았다.
- 앱과 동일하게 영어·일본어 결과를 함께 요청했다. 입력 사진은 약 640~1600px이며, 여러 가게가 보이는 안동장 사진은 앱의 정규화 크기인 긴 변 1600px로 검사했다.
- 평가 기준은 사용자가 원하는 **업종 구분**이다. 정확한 지점 확인이나 메뉴 정보의 사실 검증은 범위에 넣지 않았다.

| 실제 사진 | 기대 업종 | 기본 분석 결과 | 판정 |
| --- | --- | --- | --- |
| [불레치킨](https://commons.wikimedia.org/wiki/File:Hongdae_eatery.JPG) | 치킨 식당 | `Chicken restaurant` | 통과 |
| [죽이야기](https://commons.wikimedia.org/wiki/File:Seoul-Insadong-Gruel_shop-01.jpg) | 죽집 | `Restaurant` | 업종 통과, 세부 설명은 일반적 |
| [순대국 메뉴](https://commons.wikimedia.org/wiki/File:Sapdari_sundaekuk_(40577688255).jpg) | 식당 | `Restaurant` | 통과 |
| [안동장과 옆 가게](https://commons.wikimedia.org/wiki/File:Andongjang.jpg) | 중식당 | 옆 가게 `삼성`을 선택해 `Shopping` | **실패** |
| [경호갈비](https://commons.wikimedia.org/wiki/File:Seoul-Insadong-Restaurant-01.jpg) | 갈비 식당 | `Restaurant` | 통과 |
| [춘리마라탕](https://www.daangn.com/kr/local-profile/%EC%B6%98%EB%A6%AC%EB%A7%88%EB%9D%BC%ED%83%95-%EA%B5%AC%EB%AF%B8%EB%AC%B8%EC%84%B1%EC%A0%90-9coc3h35pyhj/) | 마라탕 식당 | `Malatang restaurant` | 통과 |
| [스타벅스 세로 간판](https://commons.wikimedia.org/wiki/File:Sign_of_a_coffee_shop_in_South_Korea.jpg) | 카페 | `cafe` | 업종 통과, 사진에 없는 완전한 한글 상호를 추정 |
| [스타벅스 매장](https://commons.wikimedia.org/wiki/File:Starbucks_in_Seoul_South_Korea.jpg) | 카페 | `Cafe` | 통과 |
| [성수동 PYLON](https://commons.wikimedia.org/wiki/File:Cafe_storefront_in_Seongsu-dong.jpg) | 카페 | `cafe` | 통과 |
| [학림다방](https://commons.wikimedia.org/wiki/File:Hakrim_Dabang_01.jpg) | 카페 | `cafe` | 업종 통과, 상호를 `하림다방`으로 오독 |
| [카페 파스쿠찌](https://commons.wikimedia.org/wiki/File:Cafe_Pascucci,_Apgujeong-dong,_Seoul,_South_Korea.jpg) | 카페 | `cafe` | 업종 통과, 원문에 없는 한글·영문 혼합 표기 생성 |
| [GS25](https://commons.wikimedia.org/wiki/File:GS25_Oksu_branch_20181122_170344.jpg) | 편의점 | `Convenience store` | 통과 |

**기본 분석의 대분류·업종 판정은 12장 중 11장 통과**했다. 처리 시간 중앙값은 약 8.5초(범위 5.5~11.2초)였다. 이는 작은 시연용 표본의 결과이며 현장 정확도를 보증하지 않는다.

## 재현한 문제와 재검사

1. 첫 실행에서 죽집을 `Shopping`, 학림다방을 `Restaurant`로 분류했다. 식사·다방의 구분과 구체적 업종 표기를 분석 지침에 추가했다. 같은 사진을 다시 분석해 각각 `Restaurant`, `cafe`로 바뀐 것을 확인했다.
2. 안동장 사진은 가게 세 곳이 함께 보여 기본 분석이 옆 가게의 큰 `삼성` 간판을 선택한다. 긴 변 1600px 사진에서 사용자가 `안동장`을 초점 문구로 지정하면 `Chinese Restaurant`로 판별된다. 기본 자동 선택 문제는 남아 있다.
3. 학림다방도 `학림다방`을 초점 문구로 지정하면 이름과 카페 분류가 정확해졌다. 기본 분석의 상호 오독은 남아 있다.
4. 춘리마라탕은 `마라탕 식당`으로 구체적으로 설명한다. **라돌이마라탕의 실제 매장 사진은 찾지 못해 직접 검증하지 않았다.**

서버 회귀 테스트는 `node --test server/*.test.mjs`로 **35/35 통과**했다. 테스트 중 localhost 바인딩이 필요한 항목은 정상 네트워크 권한에서 실행했다. 변경된 로컬 데모 서버를 재시작하고 새 토큰을 넣어 iPhone 앱을 다시 빌드·설치했다. iPhone이 잠겨 있어 자동 실행 명령은 거부되었으며, 설치 자체는 성공했다.

## 시연 시 권장 입력

- [GS25](https://commons.wikimedia.org/wiki/File:GS25_Oksu_branch_20181122_170344.jpg), [춘리마라탕](https://www.daangn.com/kr/local-profile/%EC%B6%98%EB%A6%AC%EB%A7%88%EB%9D%BC%ED%83%95-%EA%B5%AC%EB%AF%B8%EB%AC%B8%EC%84%B1%EC%A0%90-9coc3h35pyhj/), [스타벅스 매장](https://commons.wikimedia.org/wiki/File:Starbucks_in_Seoul_South_Korea.jpg)처럼 간판과 출입구가 선명한 사진을 사용한다.
- 여러 가게가 함께 나오면 분석할 간판을 크게 찍는다. 앱의 OCR 후보 또는 수동 입력으로 초점 문구를 지정해 다시 분석할 수 있다.
- 업종 설명을 중심으로 시연한다. 상호명과 다국어 문장이 일부 사진에서 정확하지 않았다.

## 불투명한 상호의 업종 오분류 재현·수정 (2026-10-25)

- 사용자 제공 `우대포` 실사진(635×395px)을 현재 `qwen3-vl:4b-instruct`와 `server/vision-analyzer.mjs`에 그대로 넣어 재현했다. 변경 전에는 상호 `우대포`를 읽었지만 `categoryID=shopping`, 영어 `placeType=Shopping`을 반환했다. 근거는 상호와 `출입문`이 보인다는 점뿐으로, 소매점이라는 결론을 뒷받침하지 못했다(약 11.5초).
- 분석 지침에 같은 가게의 작은 보조 문구·창문 글씨·메뉴판을 업종 단서로 확인하고, 상호와 출입문만으로 소매점 등 특정 업종을 추정하지 않도록 추가했다. 여러 가게가 섞여 단서를 한 가게에 귀속할 수 없으면 불확실하다고 표시하고 한 가게를 가까이 찍도록 안내한다.
- 동일 사진 재검사에서 `categoryID=restaurant`, 영어 `placeType=Restaurant`로 바뀌고, 실제 간판의 `참숯구이`를 근거로 제시했다(약 8.6초). 일본어 결과에도 해당 보조 문구가 반영됐다.
- 변경 전 실패하던 정책 회귀 테스트를 추가해 수정 후 통과시켰다. 전체 서버 테스트 **36/36 통과**, `git diff --check` 통과. Mac의 로컬 분석 게이트웨이를 새 코드로 실행하고 새 임시 토큰을 넣어 iPhone 앱을 재빌드·설치·실행했다. iPhone 화면에서 이 사진을 직접 다시 선택해 보는 조작은 수행하지 않았다.
- 이 한 장의 개선은 모든 상호·사진에 대한 정확도를 보장하지 않는다. 네이버 지역 검색 결과와 업종을 결합하는 기능은 아직 구현하지 않았다.

## 한자·로마자 간판의 남은 한계 (2026-10-25)

- 사용자 제공 `韓貞仙 / HANJUNGSUN` 사진(512×512px)을 현재 로컬 모델로 재현했다. 한글이 인쇄되지 않았는데도 결과의 간판 문구가 `한정선`이었고, 도자기 진열만을 근거로 `Cafe`라고 단정했다.
- 같은 사진에서 Apple Vision 다국어 글자 인식은 `HANJUNGSUN`을 찾았다. 별도 글자 판독 작업을 시킨 로컬 모델은 `韓貞仙`과 `HANJUNGSUN`을 그대로 읽고 업종을 `unknown`으로 답했다.
- 한자·로마자 보존과 장식물만으로 업종을 단정하지 말라는 분석 문구를 시험했지만, 통합 분석 결과는 여전히 `한정선`·`Cafe`였다. 효과가 없는 문구 수정은 적용하지 않았다.
- 후속 조치: 글자 판독과 업종 추론을 분리하고, 사진에 없는 한글 표기와 근거 없는 업종을 결과 검증 단계에서 차단해야 한다. 현재 iPhone 앱은 `ko-KR` OCR 후보 중 한글만 표시하므로 영문·한자 후보도 다루도록 별도 구현이 필요하다. 네이버 검색 연동은 보류 상태다.

## 한자·로마자 및 근거 없는 업종 판정 수정 (2026-10-25)

- 위 실패를 변경 전 로컬 모델에서 다시 확인했다. `韓貞仙 / HANJUNGSUN` 사진에 인쇄되지 않은 `한정선`을 만들고, 진열된 도자기만으로 `Cafe`라고 답했다. 새 서버 검증 테스트도 변경 전 `한정선`을 그대로 통과시켜 실패했다.
- 서버 분석 뒤 별도의 사진 판독 단계가 **인쇄된 상호와 업종 근거를 독립적으로 확인**한다. 두 단계가 어긋나거나 업종 단서가 부족하면 특정 업종 설명과 추측한 대체 표기를 버리고 `unknown`을 돌려준다. 영어·일본어로 한 가게와 상품·메뉴가 함께 보이게 다시 찍도록 안내한다.
- iPhone의 Apple Vision OCR이 한글·영문·한자 후보를 읽어 분석 요청에 전달한다. 서버는 분명한 로마자 OCR과 AI가 만든 한글 상호가 충돌할 때 해당 로마자 이름을 보여주고 업종을 미확인으로 처리한다. 앱은 미확인 업종을 자동 선택하지 않아 저장 전 사용자가 확인해야 한다.
- 같은 사진 재검사에서 상호를 `韓貞仙`/`HANJUNGSUN`으로 읽고 업종을 `unknown`으로 표시했다. `우대포` 실사진은 `참숯구이` 근거로 식당, GS25 실사진은 편의점으로 유지됐다. 독립 판독으로 응답 시간이 늘어 이 재검사에서 약 5~13초였다.
- 변경 전 실패한 서버·iOS 테스트를 수정 후 재실행했다. 서버 전체 **44/44**, Swift 코어 **52/52**, 관련 시뮬레이터 UI **3/3** 통과. 네이버 검색은 연결하지 않았다. 불투명한 상호의 실제 업종은 사진에 단서가 없으면 여전히 확인할 수 없으며, 현장 전체 간판의 정확도를 보증하지 않는다.
