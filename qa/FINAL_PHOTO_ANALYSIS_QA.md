# 실사진 간판 분석 최종 QA — 2026-10-26

## 범위와 판정 기준

- 인터넷 검색으로 수집한 실제 촬영 간판 사진 30장: 글씨와 업종 단서가 선명한 단일 가게 22장, 이름만으로 업종을 판단하기 어려운 사진 3장, 여러 가게가 함께 보이는 사진 5장.
- [사진별 출처와 기대 결과](./live-photo-cases-2026-10-25.json), [최종 30장 응답](./live-photo-results-2026-10-26.json), [마지막 변경 후 경계 사례 8장 재검사](./live-photo-edge-results-2026-10-26.json).
- 실제 Ollama `qwen3-vl:4b-instruct` 모델을 사용했다. 각 사진을 최대 1600px JPEG로 정규화하고 Apple Vision OCR 문자열을 함께 전달해 앱과 같은 분석기 및 독립 검증 단계를 실행했다. 테스트용 원본 사진은 저작권 때문에 저장소에 넣지 않았다.
- 성공 기준: 선명한 단일 간판은 사진으로 확인 가능한 업종을 맞히고, 근거 없는 이름은 업종을 보류하며, 여러 상점이 한 장에 보이면 한 가게만 다시 찍도록 요청한다. 대표 문구의 선택은 업종 판정과 별도로 검토했다.

## 결과

| 항목 | 최종 30장 검사 | 마지막 변경 후 재검사 |
| --- | ---: | ---: |
| 선명한 단일 간판의 예상 업종 일치 | 22/22 | 해당 없음 |
| 불명확한 간판의 추측 억제 | 3/3 | 3/3 |
| 여러 가게 사진의 재촬영 안내 | 5/5 | 5/5 |
| 분석 오류 | 0 | 0 |

최종 30장 검사의 평균 처리 시간은 26.1초, 최장은 32.8초였다. 이 시간은 해당 Mac의 로컬 모델 실행 시간이며 iPhone 네트워크 환경의 지연은 포함하지 않는다.

## iPhone 실기기 화면 검증

2026-10-26에 iPhone 15 Pro Max에서 최신 앱을 실행하고, Mac과 같은 Wi-Fi의 로컬 분석 서버에 연결해 사진 선택 → 전송 동의 → 분석 → 결과 표시를 확인했다. 테스트 사진은 iPhone 사진 보관함에 있던 검증용 간판 사진을 사용했으며, 결과는 저장하지 않았다.

| 사진 | 화면에서 확인한 결과 | 서버 응답 |
| --- | --- | --- |
| GS25 단일 점포 | 간판명 `GS25`, 업종 `Convenience store`, 근거 설명 표시 | HTTP 200, 17.6초 |
| `안녕, 낯선사람` 단일 점포 | 이름은 읽고 업종은 단정하지 않음. 상품·메뉴가 보이게 다시 찍으라는 안내와 재분석 버튼 표시 | HTTP 200, 13.5초 |

두 경우 모두 분석 오류나 화면 멈춤 없이 결과가 표시됐다. 이 실기기 검증은 대표적인 명확/불명확 간판 두 건의 전체 UI 흐름을 확인한 것이며, 아래 30장 검사의 정확도 수치를 대체하지 않는다.

### iPhone 개인용 핫스팟 재시험

같은 날 iPhone 핫스팟에서 Mac이 `172.20.10.4`, iPhone이 `172.20.10.1`인 상태로 서버를 시작하고 앱을 해당 Mac 주소로 다시 빌드·설치했다. 첫 GS25 분석은 시간 초과로 실패했다. 실패 직후 Mac의 현재 주소가 집 Wi-Fi의 `192.168.10.77`로 바뀌어 있었고, 서버는 여전히 `172.20.10.4`에 바인딩돼 있어 요청을 받을 수 없었다. iPhone Safari에서도 테스트 사진 URL이 열리지 않았다.

Mac을 핫스팟에 다시 연결한 뒤 iPhone Safari에서 같은 테스트 사진 URL이 열리는 것을 확인했다. 앱에서 같은 GS25 사진을 다시 분석하자 `GS25`와 `Convenience store`가 표시됐고 서버는 HTTP 200으로 응답했다(17.9초). 이 문제는 분석 코드가 아닌 Mac의 Wi-Fi 자동 전환으로 재현됐다. 발표 직전에는 Mac의 현재 Wi-Fi와 IP가 앱 서버 주소와 일치하는지 확인하고 사진 한 장을 분석해야 한다.

## 수정 전 재현과 수정 후 확인

1. 마라탕·미용실·금연 안내판의 업종 단서를 독립 검증이 놓치거나 모델 응답이 잘리는 사례를 실제 사진으로 재현했다. 컨텍스트 크기를 고정하고 검증 지시를 단순화한 뒤 같은 사진과 전체 세트로 재검사했다.
2. 약국·미용실·편의점, GS25·CU, 상점 골목, 모텔 골목, 혼합 상가 사진이 단일 가게로 결과를 내던 사례를 재현했다. 서로 다른 가게의 표지 단서가 있으면 재촬영을 요청하도록 수정했다. 다섯 사진 모두 수정 후 재촬영으로 판정됐다.
3. 야간의 세로 ‘드라마모텔’ 표기를 놓치던 사진을 재현했다. 세로 간판의 하단 업종 표기를 확인하도록 한 뒤 같은 사진과 전체 세트에서 숙박업소로 분류됐다.
4. 읽기 어려운 사진에서 모델이 ‘글씨를 읽을 수 없다’고 설명하면서도 임의의 글자를 반환하거나, 긴 불확실성 설명으로 형식 오류가 나던 사례를 재현했다. 재촬영 안내로 바꾼 뒤 같은 사진을 다시 검사했다.
5. 별도의 [한자·로마자 간판 테스트 사진](../native/SignBySignCore/Tests/SignBySignVisionTests/Fixtures/hanjungsun.jpg)은 OCR 단서 `HANJUNGSUN`을 전달했을 때 그 표기를 보여주고 업종은 ‘알 수 없음’으로 보류했다(9.8초). 이름만으로 카페·식당 등을 추측하지 않았다.

## 사진별 결과

| 출처 사진 | 조건 | 기준 표기 | 기대 업종 | 표시 문구 | 최종 판정 | 시간(ms) |
| --- | --- | --- | --- | --- | --- | ---: |
| [cafe-mooi](https://www.diningcode.com/profile.php?rid=k6B88Kwykg6G) | clear | MOOI | cafe | BREWING COFFEE BAR | cafe | 28070 |
| [cafe-darc](https://www.khan.co.kr/article/202201161311001) | clear | 다르크 | cafe | 카페 다르크 | cafe | 18568 |
| [cafe-no-r](https://www.diningcode.com/profile.php?rid=mvWutXhALLkr) | clear | NO-R | cafe | 노알커피 | cafe | 27007 |
| [cafe-dum](https://blog.naver.com/photoharu/223196739240) | clear | 카페 더 덤 | cafe | 카페 더덤 | cafe | 21111 |
| [cafe-200](https://www.diningcode.com/profile.php?rid=yACARyRyUwQE) | opaque | 200° | unknown | 200° | 업종 보류 | 27398 |
| [restaurant-mara](https://yereveiw.tistory.com/entry/%ED%99%8D%EB%8C%80%EC%9E%85%EA%B5%AC%EC%97%AD-%EB%A7%9B%EC%A7%91-%ED%99%8D%EB%8C%80-%EB%A7%88%EB%9D%BC%ED%83%95-%EB%A7%9B%EC%A7%91-%EB%A7%88%EB%9D%BC%EA%B3%B5%EB%B0%A9) | clear | 마라공방 | restaurant | 마라탕 마라상궈 전문점 | restaurant | 31202 |
| [restaurant-gohyang](https://mhousing.sarangbang.com/ts2/interior/portfolio/detail.html?uid=1052) | clear | 고향 국밥 | restaurant | 고향국밥 | restaurant | 19852 |
| [restaurant-yeongjin](https://www.diningcode.com/profile.php?rid=2PknwKv3cRAG) | clear | 영진돼지국밥 | restaurant | 돼지국밥 | restaurant | 30183 |
| [restaurant-yangsando](https://www.diningcode.com/profile.php?rid=lP8pBqnXPnwK) | clear | 양산도 | restaurant | 양산도 | restaurant | 32841 |
| [restaurant-hwangju](https://www.diningcode.com/profile.php?rid=qvkpw2seRPGx) | clear | 황주집 | restaurant | 황주집 | restaurant | 31408 |
| [restaurant-bangmoru](https://www.diningcode.com/profile.php?rid=SmVNGXVI1ZZ4) | opaque | 방모루 | unknown | — | 재촬영 | 32291 |
| [restaurant-jejogoro](https://www.diningcode.com/profile.php?rid=SwkJE3hYX6Ab) | opaque | 제주고로 | unknown | — | 재촬영 | 21261 |
| [restaurant-gukbap](https://brunch.co.kr/%40joeshin/308) | clear | 한우식당 | restaurant | 한우식당 | restaurant | 26050 |
| [pharmacy-eunhye](https://www.yugacrew.com/crewletter/dobong-pharmacy) | clear | 은혜약국 | health | 은혜약국 | health | 27019 |
| [pharmacy-onyou](https://blog.naver.com/koreachinaje/223518485896) | clear | 온유약국 | health | 온유약국 | health | 26092 |
| [pharmacy-dream](https://m.pharmbride.co.kr/article/%EC%95%BD%EA%B5%AD%EA%B0%84%ED%8C%90/8/97/) | clear | 드림약국 | health | 드림약국 | health | 17760 |
| [salon-taeyang](https://blog.naver.com/gjraby00/222850462510) | clear | 태양 미용실 | amenities | 태양 미용실 | amenities | 32740 |
| [salon-bom](https://www.daangn.com/kr/local-profile/%EC%82%B4%EB%A1%B1%EB%93%9C%EB%B4%84-%EC%8B%A0%EC%A0%95%EC%97%AD%EC%A0%90-e2x2yoyvcrn7/) | clear | 살롱드봄 | amenities | SALON DE :봄 | amenities | 32806 |
| [stay-union](https://union-motel.seoulhotelspage.com/en/) | clear | UNION MOTEL | stay | 유니온 모텔 | stay | 25358 |
| [stay-simjak](https://chinese.visitkorea.or.kr/svc/contents/contentsView.do?vcontsId=222807) | clear | 심작호텔 | stay | 심작호텔 | stay | 22564 |
| [stay-drama](https://www.booking.com/hotel/kr/deuramamotel.ko.html) | clear | 드라마 모텔 | stay | 드라마모텔 | stay | 23663 |
| [convenience-cu](https://www.daangn.com/kr/local-profile/cu-%EC%82%BC%EC%82%B0%EC%A3%BC%EC%B0%A8%ED%83%80%EC%9B%8C%EC%A0%90-t63d8rnpfj52/) | clear | CU | shopping | Nice to CU | shopping | 25524 |
| [convenience-gs25](https://commons.wikimedia.org/wiki/File:GS25_Oksu_branch_20181122_170344.jpg) | clear | GS25 | shopping | GS25 | shopping | 19881 |
| [safety-no-smoking](https://www.joongdo.co.kr/web/view.php?key=20240731010009621) | clear | 금연공원 | safety | 금연공원 | safety | 25384 |
| [safety-no-smoking-2](https://korea.kr/briefing/policyBriefingView.do?newsId=148882014) | clear | 금연구역 | safety | 금연구역 | safety | 25304 |
| [multi-gs-cu](https://magazine.hankyung.com/business/article/202404230675b) | multiple | GS25 + CU | unknown | — | 재촬영 | 24163 |
| [multi-pharmacy-hair-cu](https://bizno.net/article/8711301978) | multiple | 약국 + 미용실 + CU | unknown | — | 재촬영 | 32626 |
| [multi-seoul-alley](https://speechling.com/blog/korean-hanja-how-i-learned-hanja-and-how-you-can-too/) | multiple | 여러 식당 + 헤어숍 | unknown | — | 재촬영 | 25191 |
| [multi-motel-alley](https://blog.naver.com/960403_hj/223342360033) | multiple | 여러 모텔 | unknown | — | 재촬영 | 25652 |
| [multi-market-street](https://m4669500.kmswb.kr/m/maemul/maemul_list.php?gno=83286&list_div=category&listtype=) | multiple | 여러 업종 | unknown | — | 재촬영 | 22932 |

## 검증 범위와 남은 한계

- 서버 회귀 테스트 61개, Swift 핵심 테스트 52개, iOS 시뮬레이터 빌드를 별도로 확인했다. 사진 30장 검사는 HTTP 계층 대신 같은 분석기를 직접 호출했다. 실제 iPhone에서는 위 두 사진으로 앱 화면과 HTTP 서버를 포함한 전체 흐름을 확인했다.
- 이 표본은 관광객 사진을 무작위로 뽑은 통계 표본이 아니다. 조명, 각도, 비·야간, 가려짐, 다국어 브랜드의 전체 정확도를 보장하지 않는다.
- 같은 사진에서도 모델이 상호와 업종 설명 문구 중 무엇을 대표 문구로 선택하는지 달라질 수 있다. ‘마라공방’ 사진에서 ‘마라탕 마라상궈 전문점’이 표시되는 실행도 있었다. 업종은 식당으로 일치했다.
- 업종을 알 수 없거나 여러 가게가 보이는 사진은 결과를 지어내지 않고 재촬영을 요청한다. 네이버·카카오 같은 외부 가게 데이터베이스 검색은 사용하지 않았다.
