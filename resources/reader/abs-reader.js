import { View, makeBook } from '/abs/foliate/view.js'

let view = document.querySelector('foliate-view')
let backend = null

function initWebChannel() {
    return new Promise((resolve) => {
        if (typeof QWebChannel !== 'undefined' && qt && qt.webChannelTransport) {
            new QWebChannel(qt.webChannelTransport, (channel) => {
                backend = channel.objects.readerBridge
                resolve()
            })
        } else {
            resolve()
        }
    })
}

function sendToBackend(type, data) {
    if (backend && typeof backend.dispatch === 'function') {
        backend.dispatch(JSON.stringify({ type, ...data }))
    }
}

async function openBook(bookUrl) {
    try {
        let book = await makeBook(bookUrl)
        await view.open(book)
        view.init({ showTextStart: true })
        sendToBackend('book-ready', {})
    } catch (e) {
        console.error('Failed to open book:', e)
        sendToBackend('book-error', { message: e.message })
    }
}

function closeBook() {
    if (view) {
        view.close()
        view.remove()
        view = document.createElement('foliate-view')
        view.setAttribute('exportparts', 'head,foot,filter')
        document.body.appendChild(view)
    }
}

view.addEventListener('relocate', (e) => {
    const loc = e.detail
    let fraction = loc.fraction ?? loc.percentage ?? loc.tocItem?.fraction ?? 0
    let sectionIndex = loc.index != null ? loc.index : 0
    let cfi = loc.cfi || ''
    let pageItem = loc.pageItem || null
    let currentPage = pageItem ? pageItem.current : 0
    let totalPages = pageItem ? pageItem.total : 0
    sendToBackend('relocate', {
        fraction: fraction,
        sectionIndex: sectionIndex,
        currentPage: currentPage,
        totalPages: totalPages,
        cfi: cfi
    })
})

view.addEventListener('load', (e) => {
    sendToBackend('section-loaded', { index: e.detail.index })
})

window.addEventListener('load', async () => {
    await initWebChannel()
    let params = new URLSearchParams(window.location.search)
    let bookUrl = params.get('book')
    if (bookUrl) {
        openBook(bookUrl)
    }
})

window.openBook = openBook
window.closeBook = closeBook
window.goToFraction = (frac) => { view.goToFraction(frac) }
window.goTo = (target) => { view.goTo(target) }
window.next = () => { view.next() }
window.prev = () => { view.prev() }
window.setColorScheme = (scheme, bg) => {
    const isDark = scheme === 'dark'
    document.documentElement.classList.toggle('reader-dark', isDark)
    if (bg) document.documentElement.style.setProperty('--bg', bg)
}
window.setFontSize = (size) => { view.renderer?.setAttribute('font-size', size) }
window.setFontFamily = (family) => { view.renderer?.setAttribute('font-family', family) }
window.setLineHeight = (height) => { view.renderer?.setAttribute('line-height', height) }
window.setMargin = (margin) => { view.renderer?.setAttribute('margin', margin) }
window.getSectionFractions = () => { return view.getSectionFractions() }
