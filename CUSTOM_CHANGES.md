# 개조 내역 (Yami_Q_Ray/Feather, GitLab·GitHub 양쪽 운영)

원본 [seomin0610/Feather](https://github.com/seomin0610/Feather)의 개조판이다. GitHub 계정이 한 번 정지된 뒤 **GitLab(`gitlab.com/Yami_Q_Ray/Feather`, 공개)을 정본으로, GitHub(`github.com/pgyczmkmg8-hue/Feather`, 공개 포크)를 미러로 함께 운영한다.** 로컬 `origin`이 GitLab, `github`가 GitHub 미러다(`private`은 옛 비공개 저장소). 릴리즈·피드·다운로드는 GitLab이 먼저이고, 앱은 GitLab 피드를 읽지 못하면 GitHub 피드(`custom-repo-github.json`)로 넘어간다. 푸시는 `origin`과 `github` 둘 다에 한다(릴리즈 스크립트는 GitHub 쪽을 자동으로 맞춘다).
원본을 합칠 때 아래 개조는 반드시 유지한다.

## 유지할 것

- **번들 ID `thewonderofyou.Feather`는 바꾸지 않는다.** (`Feather.xcconfig`의 `FEATHER_PRODUCT_BUNDLE_IDENTIFIER`)
- **버전**: `FEATHER_PROJECT_VERSION`은 원본 값을 그대로 받는다. 우리 빌드 번호(`2.9.4.1` 등)는 `tools/release-custom.sh`가 빌드할 때만 붙인다.

## 개조 목록

| 기능 | 파일 |
|---|---|
| 라이브러리 "서명됨"/"가져옴" 접기 (상태 저장, 검색 중 자동 펼침) | `Feather/Views/Library/LibraryCollapsibleSection.swift`(신규), `Feather/Views/Library/LibraryView.swift`의 `LibraryCollapsibleSection` 호출과 `@AppStorage("Feather.library.is…Collapsed")` 두 줄 |
| `feather://install/<url>` 확인창 없이 다운로드 → 자동 서명·설치 | `Feather/FeatherApp.swift`의 `/install/` 처리 (`AppUpdate.downloadIDPrefix + "URLScheme_"` ID로 업데이트 흐름 재사용) |
| GitHub 토큰을 키체인 대신 앱 저장 공간에 보관 (다른 인증서로 업데이트해도 유지) | `Feather/Backend/GitHub/GitHubToken.swift`(원본 파일의 저장 방식만 교체, 키체인 토큰은 한 번 옮겨 옴), `GitHubSettingsView.swift`의 한국어 안내 두 곳. 토큰 화면·GitHub 소스·릴리즈 받기는 원본 3.0 구현을 쓴다 |
| 비공개 raw 파일 다운로드, 리다이렉트 때 인증 헤더 제거 | `DownloadManager.swift`의 `_authorizedRequest`·`willPerformHTTPRedirection`(파일 끝 확장)·`resumeDownload`의 `originalRequest` 사용 |
| 비공개 GitLab 프로젝트의 저장소 목록(raw)·릴리즈 파일 받기 (토큰) | `Feather/Backend/GitHub/GitLabAuth.swift`(신규), `Feather/Views/Settings/GitHub/GitLabTokenView.swift`(신규), `SettingsView.swift`의 "GitLab 토큰" 항목, `FeatherApp.swift`의 `NBFetchService.requestChain` GitLab 분기, `DownloadManager.swift`의 `_authorizedRequest` |
| Feather 자체 업데이트를 우리 피드에서 확인 (GitLab 먼저, 못 읽으면 GitHub 미러 피드) | `UpdateManager.swift`의 `FeatherUpdate.repositoryURL`(= GitLab API `…/repository/files/custom-repo.json/raw?ref=main`, 토큰 없이 읽음)·`mirrorRepositoryURL`(= GitHub raw `custom-repo-github.json`)·`checkFeatherUpdateNow`의 폴백과 `_readFeatherFeed`(토큰 요청이 거부되면 일반 주소로 읽음), `_featherCopiesInLibrary`의 `repositoryURLs`, `custom-repo.json`(다운로드 주소는 GitLab 릴리즈 `…/-/releases/<태그>/downloads/Feather.ipa`)·`custom-repo-github.json`(같은 피드, 다운로드 주소는 GitHub 릴리즈 `…/releases/download/<태그>/Feather.ipa`. 릴리즈 스크립트가 만든다) |
| MACHU 대체 아이콘 | `Feather/Resources/Icons/MACHU/`, `Info.plist`의 `CFBundleIcons`·`CFBundleIcons~ipad` 안 `MACHU` 항목, `AppIconView.swift`의 `"MACHU"` 섹션 |
| iPhone 가로 방향 허용 (폴더블 기기에서 전체화면) | `Feather.xcodeproj/project.pbxproj`의 `INFOPLIST_KEY_UISupportedInterfaceOrientations` (Portrait + LandscapeLeft + LandscapeRight, Debug·Release 둘 다) |
| 파일 가져오기 탐색기 기본 경로: 설정에서 고른 폴더(북마크), 없으면 iCloud Drive/Entertainment/Tech/ipa file | `Feather/Utilities/ImportDirectory.swift`, `SettingsView.swift`의 "가져오기 기본 경로" 항목·시트, `NimbleKit/.../FileImporterRepresentableView.swift`의 `initialDirectory`, `LibraryView.swift`의 `initialDirectory: ImportDirectory.url` |
| 탭바(iPad·폴더블)에서 `TabSection("Sources")` 전체 제거 — 저장소별 탭과 "모든 저장소" 탭 (저장소 탭에서 볼 수 있음) | `Feather/Views/TabView/Bars/ExtendedTabbarView.swift` (섹션, `_sources`, `viewModel`, 저장소 추가 시트, `_icon` 삭제) |
| 라이브러리의 회전(업데이트 확인) 버튼이 Feather 업데이트 확인 실패 이유를 알림으로 표시 | `LibraryView.swift` 회전 버튼의 `featherCheckError`·`featherCheckNote` 알림, `UpdateManager.swift`의 `FeatherUpdateCheck`·`checkFeatherUpdateNow`·`featherCheckError`·`_featherUpdate(in:)` |
| 앱이 포그라운드로 돌아올 때 업데이트 자동 확인 (5분 간격 제한) | `TabbarView.swift`·`ExtendedTabbarView.swift`의 `scenePhase` `.onChange`의 `interval: 60 * 5` |
| 설정 화면의 "GitLab 저장소"·"GitHub 저장소" 링크 | `SettingsView.swift`의 `_gitlabUrl`·`_githubUrl`과 `_feedback()`의 버튼 |
| 팅김 수정: 다운로드 콜백을 메인 큐에서 받음 (`downloads`·`task` 동시 접근) | `DownloadManager.swift`의 `delegateQueue: .main` |
| 팅김 수정: 설치 서버가 안 뜨면 포트를 바꿔 재시도하고, 실패해도 `try!`로 죽지 않고 알림 | `ServerInstaller.swift`의 `_start`·`startError`, `InstallPreviewView.swift`, `RemoteControlServer.swift`의 `startError` 확인 |
| 팅김 수정: 서명 화면의 확대 전환 제거 (서명 후 원본 행이 삭제되면 `Cannot morph from a view that is not in the hierarchy`) | `LibraryView.swift`의 `SigningView` `fullScreenCover` |
| GitLab 토큰 화면: 계정·가려진 토큰·권한·만료일·요청 한도 표시 | `GitLabTokenView.swift`, `GitLabAuth.swift`의 `GitLabClient` |
| 팅김 수정(2026-12-25 점검): DB 쓰기를 메인 큐로 | `FR.swift`의 `handleSource`, `CertificateFileHandler.addToDatabase`, `SourcesViewModel.fetchSources` |
| 팅김 수정(2026-12-25 점검): 빈 값 강제 풀기 제거 | `ServerInstaller+TLS.swift`의 `getLocalAddress`, `ServerInstaller+Compute.swift`, `ArchiveHandler.moveToArchive`, `InstallPreviewView.swift`, `LibraryInfoView.swift`, `CertificatesInfoView.swift`, `SourcesAddView.swift`, `SourceAppsView.swift`, `UIAlertController+Alerts.swift`(띄울 화면이 없으면 무시) |
| 다운로드: 받는 중 중복 시작 방지, 다운로드별 임시 폴더, 토큰이 거부되면(401·403·404) 토큰 없이 재시도 | `DownloadManager.swift` |
| 화면을 띄우는 `AnyApp.id` 고정 (앱이 삭제되면 `id`가 매번 바뀌던 문제) | `Storage+Shared.swift` |
| 서명: 팀 ID가 없는 프로필에서 죽지 않음, 바이너리 plist의 Watch 확장 ID 변경, 고른 dylib을 옮기지 않고 복사(재시도 가능) | `SigningHandler.swift`, `TweakHandler.swift` |
| 알림이 다른 화면과 겹쳐 뜨지 못하면 서명·가져오기가 영원히 멈추던 문제 | `Storage+Shared.swift`의 `_askToReplace`, `VerificationWarningView.swift` |
| 서명 직후 설치 팝업이 두 번 뜨던 문제 (`onAppear`가 두 번 불림) | `InstallPreviewView.swift`의 `_hasStartedInstall` |
| iPad에서 창을 하나만 사용 (공유로 열 때마다 새 창이 생겨 설치 팝업이 창 수만큼 뜨던 문제) | `Info.plist`의 `UIApplicationSceneManifest`, `project.pbxproj`의 `UIApplicationSceneManifest_Generation` = NO |
| 서명 화면의 이름·식별자 편집에 "이 앱에 항상 적용"(원본의 자동 교체 규칙에 저장), 재설정해도 규칙 유지, 공백 제거 | `SigningPropertiesView.swift`, `SigningView.swift`의 `_applyRules`, `ConfigurationDictAddView.swift` |
| 앱(번들 ID)마다 서명 인증서 자동 선택 (서명 화면 토글, 설정 → 서명 옵션 → 인증서, 원격 CLI) | `OptionsManager.swift`의 `certificates`·`certificateUUID`, `SigningView.swift`, `ConfigurationCertificatesView.swift`(신규), `ConfigurationView.swift`, `RemoteControlServer.swift` |
| 릴리즈 때 최신 IPA 1개만 iCloud Drive `Entertainment/Tech/ipa file/Output`에 보관 (이전 Feather IPA는 삭제) | `tools/export-ipa.sh`(신규), `tools/release-custom.sh` |
| 소스 가져오기: 결과 누락과 끝나지 않는 로딩 수정 | `SourcesAddView.swift` |
| 원본 자동 동기화 | GitHub: `.github/workflows/sync_upstream.yml`이 매일 GitHub `main`에 머지한다(GitLab에서는 돌지 않는다). 로컬: `tools/sync-upstream.sh`(GitLab과 GitHub에 push). GitHub가 먼저 머지했다면 `git fetch github && git merge github/main` 한 뒤 양쪽에 push한다 |
| 우리 릴리즈 | `tools/release-custom.sh` (GitLab에 `glab release create`로 올리고 `custom-repo.json`·`custom-repo-github.json`을 갱신. 이어서 `tools/mirror-github.sh`가 GitHub에 `main`·태그·릴리즈(IPA)를 미러링하며, 실패해도 경고만 한다. 태그 `custom-<버전>`, `v*` 태그는 쓰지 않는다) |
| 원본 `update_repo` 워크플로가 우리 릴리즈에 돌지 않게 | `.github/workflows/update_repo.yml`의 job `if: startsWith(…, 'v')` |

## 비공개 저장소와 GitHub 토큰

이 저장소는 공개지만, **설정 → GitHub 토큰 기능은 유지한다.** 비공개 GitHub 저장소의 릴리즈·raw 파일을 받는 데 쓰기 때문이다.

- 토큰은 앱 안에서 사용자가 직접 입력하며, 기기에만 저장된다. 저장소나 채팅에 적지 않는다.
- 이 저장소는 GitLab·GitHub 둘 다 공개라 **업데이트 확인에 토큰이 필요 없다.** GitHub 토큰은 GitHub 주소에만, GitLab 토큰은 gitlab.com에만 붙는다. 저장된 토큰이 만료돼도 공개 피드는 일반 주소로 읽는다.
- 이 포크를 쓰는 다른 사람도 **자기만의 비공개 저장소**로 앱 소스나 업데이트 피드를 운영할 수 있다. 그럴 때는 자기 토큰(`repo` 읽기 권한)을 설정에 넣으면 된다.
- 비공개 저장소를 쓰려면 `FeatherUpdate.repositoryURL`·`mirrorRepositoryURL`(`UpdateManager.swift`)과 `tools/release-custom.sh`의 `REPO`·`GITHUB_REPO`·`URL`, `tools/mirror-github.sh`의 `GITLAB_REPO`·`GITHUB_REPO`, `custom-repo.json`·`custom-repo-github.json`의 주소를 자기 저장소로 바꾼다. 한 곳만 쓸 거면 `mirrorRepositoryURL`을 `repositoryURLs`에서 빼고 릴리즈 스크립트의 미러 단계를 지운다.

## 원본의 `app-repo.json`

원본 것을 그대로 받는다. 우리 업데이트 정보는 `custom-repo.json`에만 쓴다.

## 원본 업데이트 반영 기록

<!-- 날짜 · 합친 원본 커밋 · 충돌 처리 · 릴리즈 -->

- 2026-12-01 · seomin0610 3.0 (`6b314bb`) · 충돌 7개. 원본이 GitHub 토큰·소스 기능을 추가해 우리 `GitHubAuth`·`GitHubTokenView`는 삭제하고 원본 구현에 개조(파일 저장, GitLab, raw 다운로드)만 얹음. 라이브러리 업데이트 확인 버튼은 원본이 없앴지만 유지.
- 2026-12-29 · seomin0610 `e4ca869`(3.1 이후 수정 2개) · 충돌 2개(`Storage+Shared.swift`, `LibraryView.swift`)는 우리 쪽 유지: `AnyApp.id` 고정은 이미 같은 수정이 있고, 서명 화면은 확대 전환을 계속 쓰지 않음. 확대 전환 팅김 방지(`View+compatNavTransition.swift`)는 원본 것을 받음(뉴스 화면에 적용).
