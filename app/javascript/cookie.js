const ONE_YEAR = 60 * 60 * 24 * 365

// 화면 상태를 서버도 읽을 수 있게 쿠키에 적는다.
export function writeCookie(name, value) {
    document.cookie = `${name}=${value}; path=/; max-age=${ONE_YEAR}; samesite=lax`
}
