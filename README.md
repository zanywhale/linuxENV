# linuxENV

Ubuntu 26.04.1 LTS용 개발 환경 설치 스크립트입니다. Ubuntu의 `universe` 패키지 저장소가 활성화된 환경에서 일반 사용자로 실행하세요. 시스템 패키지와 서비스 설정에 필요한 단계에서 스크립트가 `sudo`를 호출합니다.

```bash
./auto.sh
```

- btop, htop, fzf, fd, ripgrep(`rg`), ncdu, Git, Vim, tmux, Zsh, OpenSSH 등 기본 도구를 설치합니다. Ubuntu의 `fd-find`가 제공하는 `fdfind`를 `fd`로도 사용할 수 있게 연결합니다.
- Docker Engine, Compose, Buildx를 설치하고 `docker.service`를 활성화해 로컬 데몬에 연결되는지 확인합니다. 새 환경은 Ubuntu 패키지를 사용합니다. Docker CE가 이미 있으면 해당 패키지 계열에서 빠진 구성요소를 설치합니다.
- Bash와 Zsh에서 fzf의 `Ctrl-R` 히스토리 검색, `Ctrl-T` 파일 검색, `Alt-C` 디렉터리 이동, `**` + `Tab` 자동완성을 설정합니다. 새 터미널에서 적용됩니다. 새 Zsh 설정에는 Oh My Zsh, 자동 제안, 구문 강조를 함께 설정합니다. 기존 셸과 tmux 설정 파일은 보존합니다.

## 선택 옵션

| 명령 | 동작 |
| --- | --- |
| `./auto.sh --codex` | Codex CLI를 설치합니다. |
| `./auto.sh --claude-code` | Claude Code를 설치합니다. |
| `./auto.sh --codex --claude-code` | 두 CLI를 모두 설치합니다. |
| `./auto.sh --chsh` | 현재 계정의 기본 로그인 셸을 Zsh로 변경합니다. 다시 로그인하면 적용됩니다. |
| `./auto.sh --docker-group` | 현재 계정을 `docker` 그룹에 추가합니다. 이 그룹은 사실상 root 권한을 가지며, 그룹 변경은 다시 로그인하면 적용됩니다. |
| `./install-debug.sh` | GCC와 빌드 도구, binutils, GDB, patchelf, Python 가상환경을 별도로 설치합니다. |
| `./install-cputemp.sh` | `lm-sensors`를 설치하고 `cputemp` 명령을 등록합니다. |

AI CLI는 각 공식 설치 프로그램을 사용자 권한으로 실행합니다. 새 터미널에서 `codex` 또는 `claude`를 실행해 처음 로그인합니다. 옵션은 조합할 수 있습니다.

Docker는 기본적으로 `sudo`로 실행할 수 있습니다.

```bash
sudo docker run --rm hello-world
sudo docker compose version
```

## CPU 온도와 팬 상태

필요할 때 별도 설치 스크립트를 실행하세요. 설치 후에는 일반 사용자로 어느 디렉터리에서든 `cputemp`를 실행할 수 있습니다.

```bash
./install-cputemp.sh
cputemp
```

CPU 온도는 AMD `k10temp` 또는 Intel `coretemp`에서 읽습니다. Nuvoton `nct6798`이 있는 기존 구성에서는 `pwm2`와 `fan2`가 라디에이터 팬에 연결되어 있고, `fan6`도 함께 표시합니다. 해당 보드에서 `./install-cputemp.sh --nuvoton`으로 설치하면 `nct6775` 모듈을 즉시 로드하고 부팅 시에도 로드하도록 등록합니다.

`cputemp`는 센서 값과 `radiator-fan.service`의 실행 상태를 조회합니다. 팬 제어는 BIOS나 별도로 구성한 서비스에서 담당합니다.

## Docker 별칭

```bash
alias dockerExit='docker ps --filter status=exited -q | xargs -r docker rm'
```
