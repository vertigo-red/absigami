import { View, makeBook } from '/abs/foliate/view.js'

let view = document.querySelector('foliate-view')
let backend = null

function initWebChannel() {
    return new Promise((resolve) => {
        if (typeof QWebChannel !== 'undefined' && qt && qt.webChannelTransport) {
            console.log('initWebChannel: creating QWebChannel')
            new QWebChannel(qt.webChannelTransport, (channel) => {
                backend = channel.objects.readerBridge
                console.log('initWebChannel: backend=' + (backend ? 'OK' : 'null') + ', keys=' + Object.keys(channel.objects).join(','))
                resolve()
            })
        } else {
            console.log('initWebChannel: not available, QWebChannel=' + typeof QWebChannel + ' qt=' + typeof qt + ' transport=' + typeof (qt && qt.webChannelTransport))
            resolve()
        }
    })
}

function sendToBackend(type, data) {
    console.log('sendToBackend: type=' + type + ' backend=' + (backend ? typeof backend.dispatch : 'null'))
    if (backend && typeof backend.dispatch === 'function') {
        backend.dispatch(JSON.stringify({ type, ...data }))
    }
}

async function openBook(bookUrl) {
    console.log('openBook: starting with url=' + bookUrl)
    try {
        console.log('openBook: calling makeBook...')
        let book = await makeBook(bookUrl)
        console.log('openBook: makeBook done, calling view.open...')
        await view.open(book)
        console.log('openBook: view.open done, calling view.init...')
        view.init({ showTextStart: true })
        console.log('openBook: view.init done, sending book-ready')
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
window.setColorScheme = (scheme) => { view.renderer?.setAttribute('colorscheme', scheme) }
window.setFontSize = (size) => { view.renderer?.setAttribute('font-size', size) }
window.setFontFamily = (family) => { view.renderer?.setAttribute('font-family', family) }
window.setLineHeight = (height) => { view.renderer?.setAttribute('line-height', height) }
window.setMargin = (margin) => { view.renderer?.setAttribute('margin', margin) }
window.getSectionFractions = () => { return view.getSectionFractions() }
