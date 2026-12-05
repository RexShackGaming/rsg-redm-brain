(function () {
    "use strict";

    const resourceName = (window.GetParentResourceName && window.GetParentResourceName()) || "rsg-character";

    const app = document.getElementById("app");
    const menuPanel = document.getElementById("menu-panel");
    const menuTitle = document.getElementById("menu-title");
    const menuSubtitle = document.getElementById("menu-subtitle");
    const menuList = document.getElementById("menu-list");
    const btnBack = document.getElementById("btn-back");

    const dialogModal = document.getElementById("dialog-modal");
    const dialogTitle = document.getElementById("dialog-title");
    const dialogFields = document.getElementById("dialog-fields");
    const dialogSubmit = document.getElementById("dialog-submit");
    const dialogCancel = document.getElementById("dialog-cancel");

    const alertModal = document.getElementById("alert-modal");
    const alertTitle = document.getElementById("alert-title");
    const alertConfirm = document.getElementById("alert-confirm");
    const alertCancel = document.getElementById("alert-cancel");

    const charInfoPanel = document.getElementById("char-info-panel");
    const charInfoName = document.getElementById("char-info-name");
    const charInfoSlot = document.getElementById("char-info-slot");
    const charSelectHeader = document.getElementById("char-select-header");
    const charSelectHints = document.getElementById("char-select-hints");
    const charInfoRows = document.getElementById("char-info-rows");
    const charInfoJobLabel = document.getElementById("char-info-job-label");
    const charInfoJob = document.getElementById("char-info-job");
    const charInfoBirthdateLabel = document.getElementById("char-info-birthdate-label");
    const charInfoBirthdate = document.getElementById("char-info-birthdate");
    const charInfoNationalityLabel = document.getElementById("char-info-nationality-label");
    const charInfoNationality = document.getElementById("char-info-nationality");
    const charInfoCashLabel = document.getElementById("char-info-cash-label");
    const charInfoCash = document.getElementById("char-info-cash");
    const charInfoDescEl = document.getElementById("char-info-desc");
    const charInfoGenderRow = document.getElementById("char-info-gender");
    const charInfoGenderMale = document.getElementById("char-info-gender-male");
    const charInfoGenderFemale = document.getElementById("char-info-gender-female");
    const charInfoPlay = document.getElementById("char-info-play");
    const charInfoDelete = document.getElementById("char-info-delete");

    const loadingScreen = document.getElementById("loading-screen");
    const loadingText = document.getElementById("loading-text");

    const spawnSelectPanel = document.getElementById("spawn-select-panel");
    const spawnSelectTitle = document.getElementById("spawn-select-title");
    const spawnSelectSubtitle = document.getElementById("spawn-select-subtitle");
    const spawnSelectCards = document.getElementById("spawn-select-cards");

    const cameraMoveBar = document.getElementById("camera-move-bar");
    const camUpBtn = document.getElementById("cam-up");
    const camDownBtn = document.getElementById("cam-down");
    const camZoomInBtn = document.getElementById("cam-zoom-in");
    const camZoomOutBtn = document.getElementById("cam-zoom-out");
    const camRotateLeftBtn = document.getElementById("cam-rotate-left");
    const camRotateRightBtn = document.getElementById("cam-rotate-right");
    const camRotateLabel = document.getElementById("cam-rotate-label");
    const camHeightLabel = document.getElementById("cam-height-label");
    const camZoomLabel = document.getElementById("cam-zoom-label");
    const camResetBtn = document.getElementById("cam-reset");
    const camResetLabel = document.getElementById("cam-reset-label");

    let currentElements = [];
    const strings = { day: "", month: "", year: "", required: "", dateRange: "%s - %s", slot: "%s / %s" };

    let charInfoPlayLabel = "Play";
    let charInfoCreateLabel = "Create";
    let charInfoCanDelete = true;

    function applyLocale(msg) {
        const s = (msg && msg.strings) || {};
        if (typeof s.back === "string") btnBack.title = s.back;
        if (s.camera) {
            if (camRotateLabel && typeof s.camera.rotate === "string") camRotateLabel.textContent = s.camera.rotate;
            if (camHeightLabel && typeof s.camera.height === "string") camHeightLabel.textContent = s.camera.height;
            if (camZoomLabel && typeof s.camera.zoom === "string") camZoomLabel.textContent = s.camera.zoom;
            if (camRotateLeftBtn && typeof s.camera.rotateLeftTitle === "string") camRotateLeftBtn.title = s.camera.rotateLeftTitle;
            if (camRotateRightBtn && typeof s.camera.rotateRightTitle === "string") camRotateRightBtn.title = s.camera.rotateRightTitle;
            if (camUpBtn && typeof s.camera.upTitle === "string") camUpBtn.title = s.camera.upTitle;
            if (camDownBtn && typeof s.camera.downTitle === "string") camDownBtn.title = s.camera.downTitle;
            if (camZoomInBtn && typeof s.camera.zoomInTitle === "string") camZoomInBtn.title = s.camera.zoomInTitle;
            if (camZoomOutBtn && typeof s.camera.zoomOutTitle === "string") camZoomOutBtn.title = s.camera.zoomOutTitle;
            if (camResetLabel && typeof s.camera.reset === "string") camResetLabel.textContent = s.camera.reset;
            if (camResetBtn && typeof s.camera.resetTitle === "string") camResetBtn.title = s.camera.resetTitle;
        }
        ["day", "month", "year", "required", "dateRange"].forEach((k) => { if (typeof s[k] === "string") strings[k] = s[k]; });
        if (s.charSelect) {
            const text = (id, value) => { if (typeof value === "string") document.getElementById(id).textContent = value; };
            text("char-select-title", s.charSelect.title);
            text("hint-browse", s.charSelect.browse);
            text("hint-play", s.charSelect.play);
            text("hint-delete", s.charSelect.delete);
            if (typeof s.charSelect.slot === "string") strings.slot = s.charSelect.slot;
            charSelectHints.dataset.keys = s.charSelect.showKeys ? "1" : "";
        }
        if (s.charInfo) {
            if (charInfoJobLabel && typeof s.charInfo.job === "string") charInfoJobLabel.textContent = s.charInfo.job;
            if (charInfoBirthdateLabel && typeof s.charInfo.birthdate === "string") charInfoBirthdateLabel.textContent = s.charInfo.birthdate;
            if (charInfoNationalityLabel && typeof s.charInfo.nationality === "string") charInfoNationalityLabel.textContent = s.charInfo.nationality;
            if (charInfoCashLabel && typeof s.charInfo.cash === "string") charInfoCashLabel.textContent = s.charInfo.cash;
            if (typeof s.charInfo.play === "string") charInfoPlayLabel = s.charInfo.play;
            if (typeof s.charInfo.create === "string") charInfoCreateLabel = s.charInfo.create;
            if (typeof s.charInfo.canDelete === "boolean") charInfoCanDelete = s.charInfo.canDelete;
            if (charInfoGenderMale && typeof s.charInfo.genderMale === "string") charInfoGenderMale.textContent = s.charInfo.genderMale;
            if (charInfoGenderFemale && typeof s.charInfo.genderFemale === "string") charInfoGenderFemale.textContent = s.charInfo.genderFemale;
            if (charInfoDelete && typeof s.charInfo.delete === "string") charInfoDelete.textContent = s.charInfo.delete;
        }
        if (typeof s.cancel === "string") {
            dialogCancel.textContent = s.cancel;
            alertCancel.textContent = s.cancel;
        }
        if (typeof s.confirm === "string") {
            dialogSubmit.textContent = s.confirm;
            alertConfirm.textContent = s.confirm;
        }
    }

    function post(cb, data) {
        fetch(`https://${resourceName}/${cb}`, {
            method: "POST",
            headers: { "Content-Type": "application/json; charset=UTF-8" },
            body: JSON.stringify(data || {})
        }).catch((err) => {
            console.warn(`[rsg-character] post("${cb}") failed:`, err);
        });
    }

    function show(el) { el.classList.remove("hidden"); }
    function hide(el) { el.classList.add("hidden"); }

    function clamp(v, min, max) { return Math.min(max, Math.max(min, v)); }

    function renderMenu(payload) {
        currentElements = payload.elements || [];
        menuTitle.textContent = payload.title || "";
        menuSubtitle.textContent = payload.subtitle || "";
        menuList.innerHTML = "";

        if (cameraMoveBar) {
            if (payload.hideCameraBar) {
                hide(cameraMoveBar);
            } else {
                show(cameraMoveBar);
            }
        }

        let groupBox = null, groupKey = null;
        currentElements.forEach((el, index) => {
            if (el.type === "section") {
                const h = document.createElement("div");
                h.className = "menu-section";
                h.textContent = stripTags(el.label);
                groupBox = null; groupKey = null;
                menuList.appendChild(h);
                return;
            }
            const row = el.type === "slider" ? buildSliderRow(el, index) : buildListRow(el, index);
            if (el.group != null) {
                if (!groupBox || groupKey !== el.group) {
                    groupBox = document.createElement("div");
                    groupBox.className = "row-group";
                    groupKey = el.group;
                    menuList.appendChild(groupBox);
                }
                groupBox.appendChild(row);
            } else {
                groupBox = null; groupKey = null;
                menuList.appendChild(row);
            }
        });

        show(app);
        show(menuPanel);
    }

    function stripTags(html) {
        if (!html) return "";
        // parsed in an inert document: nothing in the string is loaded or run
        return new DOMParser().parseFromString(String(html), "text/html").body.textContent || "";
    }

    function buildListRow(el, index) {
        const row = document.createElement("div");
        row.className = "row" + (el.cta ? " row-cta" : "") + (el.highlight ? " row-highlight" : "") + (el.danger ? " row-danger" : "") + (el.disabled ? " disabled" : "");

        const icon = document.createElement("div");
        icon.className = "row-icon";
        row.appendChild(icon);

        const body = document.createElement("div");
        body.className = "row-body";

        const title = document.createElement("div");
        title.className = "row-title";
        title.innerHTML = el.label || "";
        body.appendChild(title);

        const desc = stripTags(el.desc);
        if (desc) {
            const descEl = document.createElement("div");
            descEl.className = "row-desc";
            descEl.textContent = desc;
            body.appendChild(descEl);
        }
        row.appendChild(body);

        if (!el.disabled) {
            row.addEventListener("click", () => post("select", { index }));
        }

        return row;
    }

    function buildSliderRow(el, index) {
        const row = document.createElement("div");
        row.className = "row slider-row";

        const top = document.createElement("div");
        top.className = "slider-top";
        const label = document.createElement("span");
        label.innerHTML = el.label || "";
        const value = document.createElement("span");
        value.className = "slider-value";
        const fmt = (v) => el.showCount !== false ? `${v}/${typeof el.max === "number" ? el.max : 0}` : v;
        value.textContent = fmt(el.value);
        top.appendChild(label);
        top.appendChild(value);
        row.appendChild(top);

        const controls = document.createElement("div");
        controls.className = "slider-controls";

        const min = typeof el.min === "number" ? el.min : 0;
        const max = typeof el.max === "number" ? el.max : 100;
        const hop = el.hop && el.hop > 0 ? el.hop : 1;

        const left = document.createElement("div");
        left.className = "slider-arrow";
        left.textContent = "‹";

        const track = document.createElement("div");
        track.className = "slider-track";
        const fill = document.createElement("div");
        fill.className = "slider-fill";
        track.appendChild(fill);

        const right = document.createElement("div");
        right.className = "slider-arrow";
        right.textContent = "›";

        function pct(v) {
            if (max === min) return 0;
            return clamp(((v - min) / (max - min)) * 100, 0, 100);
        }

        function setValue(v) {
            v = clamp(v, min, max);
            el.value = v;
            value.textContent = fmt(v);
            fill.style.width = pct(v) + "%";
            post("sliderChange", { index, value: v });
        }

        fill.style.width = pct(el.value) + "%";

        left.addEventListener("click", () => setValue((el.value || 0) - hop));
        right.addEventListener("click", () => setValue((el.value || 0) + hop));
        track.addEventListener("click", (ev) => {
            const rect = track.getBoundingClientRect();
            const ratio = clamp((ev.clientX - rect.left) / rect.width, 0, 1);
            setValue(Math.round(min + ratio * (max - min)));
        });

        controls.appendChild(left);
        controls.appendChild(track);
        controls.appendChild(right);
        row.appendChild(controls);

        return row;
    }

    let selectedGender = "male";

    function setSelectedGender(gender) {
        selectedGender = gender === "female" ? "female" : "male";
        charInfoGenderMale.classList.toggle("selected", selectedGender === "male");
        charInfoGenderFemale.classList.toggle("selected", selectedGender === "female");
    }

    function showCharInfo(msg) {
        charInfoName.textContent = msg.name || "";
        const position = [msg.slot, msg.total];
        charInfoSlot.textContent = msg.slot ? strings.slot.replace(/%s/g, () => position.shift()) : "";
        show(charSelectHeader);
        if (charSelectHints.dataset.keys) show(charSelectHints);
        document.getElementById("hint-delete-box").classList.toggle("hidden", !!msg.empty || !charInfoCanDelete);
        charInfoPanel.classList.toggle("empty-slot", !!msg.empty);

        if (msg.empty) {
            hide(charInfoRows);
            show(charInfoDescEl);
            charInfoDescEl.textContent = msg.desc || "";
            hide(charInfoDelete);
            charInfoPlay.textContent = charInfoCreateLabel;
            show(charInfoGenderRow);
            setSelectedGender("male");
            post("charInfoGenderChange", { gender: "male" });
        } else {
            show(charInfoRows);
            hide(charInfoDescEl);
            charInfoJob.textContent = msg.job || "";
            charInfoBirthdate.textContent = msg.birthdate || "";
            charInfoNationality.textContent = msg.nationality || "";
            charInfoCash.textContent = msg.cash || "";
            if (charInfoCanDelete) show(charInfoDelete); else hide(charInfoDelete);
            charInfoPlay.textContent = charInfoPlayLabel;
            hide(charInfoGenderRow);
        }

        show(app);
        show(charInfoPanel);
    }

    function hideCharSelect() {
        hide(charInfoPanel);
        hide(charSelectHeader);
        hide(charSelectHints);
    }

    function hideCharInfo() {
        hideCharSelect();
        if (menuPanel.classList.contains("hidden")
            && dialogModal.classList.contains("hidden")
            && alertModal.classList.contains("hidden")) {
            hide(app);
        }
    }

    charInfoGenderMale.addEventListener("click", () => {
        setSelectedGender("male");
        post("charInfoGenderChange", { gender: "male" });
    });
    charInfoGenderFemale.addEventListener("click", () => {
        setSelectedGender("female");
        post("charInfoGenderChange", { gender: "female" });
    });

    charInfoPlay.addEventListener("click", () => post("charInfoPlay", {}));
    charInfoDelete.addEventListener("click", () => post("charInfoDelete", {}));

    function closeAll() {
        hide(menuPanel);
        hide(dialogModal);
        hide(alertModal);
        hideCharSelect();
        hide(app);
    }

    let dialogFieldDefs = [];

    // close an open dialog dropdown when clicking anywhere else
    document.addEventListener("mousedown", (e) => {
        dialogFields.querySelectorAll(".dd.open").forEach((dd) => { if (!dd.contains(e.target)) dd.classList.remove("open"); });
    });

    function openDialog(msg) {
        dialogFieldDefs = msg.fields || [];
        dialogTitle.textContent = msg.header || "";
        dialogFields.innerHTML = "";

        dialogFieldDefs.forEach((f, i) => {
            const wrap = document.createElement("div");
            wrap.className = "modal-field";
            const label = document.createElement("label");
            label.textContent = f.label || "";
            wrap.appendChild(label);

            if (f.type === "select") {
                // Native <select> popups crash RedM's CEF - HTML dropdown; the hidden input holds the value
                const hidden = document.createElement("input");
                hidden.type = "hidden";
                hidden.dataset.index = i;
                const dd = document.createElement("div");
                dd.className = "dd";
                const head = document.createElement("button");
                head.type = "button";
                head.className = "dd-head";
                const text = document.createElement("span");
                text.className = "dd-value placeholder";
                text.textContent = f.placeholder || "";
                const arrow = document.createElement("span");
                arrow.className = "dd-arrow";
                arrow.textContent = "\u25BE";
                head.append(text, arrow);
                // the list sits in the page flow, so the scrolling modal can never clip it
                const list = document.createElement("div");
                list.className = "dd-menu";
                (f.options || []).forEach((opt) => {
                    const value = typeof opt === "string" ? opt : opt.value;
                    const optLabel = typeof opt === "string" ? opt : (opt.label || opt.value);
                    const row = document.createElement("button");
                    row.type = "button";
                    row.className = "dd-opt";
                    row.textContent = optLabel;
                    const pick = () => {
                        hidden.value = value;
                        text.textContent = optLabel;
                        text.classList.remove("placeholder");
                        list.querySelectorAll(".dd-opt").forEach((o) => o.classList.toggle("selected", o === row));
                        dd.classList.remove("open");
                    };
                    row.addEventListener("click", pick);
                    if (f.default && value === f.default) pick();
                    list.appendChild(row);
                });
                head.addEventListener("click", () => dd.classList.toggle("open"));
                dd.append(head, list);
                wrap.append(dd, hidden);
            } else if (f.type === "date") {
                // Native date pickers and <select> popups crash RedM's CEF - use -/+ steppers instead
                const hidden = document.createElement("input");
                hidden.type = "hidden";
                hidden.dataset.index = i;
                const minDate = f.min || "1750-01-01";
                const maxDate = f.max || "1900-12-31";
                const minY = parseInt(minDate.slice(0, 4), 10);
                const maxY = parseInt(maxDate.slice(0, 4), 10);
                const def = /^\d{4}-\d{2}-\d{2}$/.test(f.default || "") ? f.default : minDate;
                const date = { y: +def.slice(0, 4), m: +def.slice(5, 7), d: +def.slice(8, 10) };
                const pad = (n) => String(n).padStart(2, "0");
                const daysIn = (y, m) => new Date(y, m, 0).getDate();
                const row = document.createElement("div");
                row.className = "date-stepper-row";
                const parts = {};

                const render = () => {
                    date.y = Math.min(maxY, Math.max(minY, date.y));
                    date.d = Math.min(date.d, daysIn(date.y, date.m));
                    parts.d.textContent = String(date.d);
                    parts.m.textContent = pad(date.m);
                    parts.y.value = String(date.y);
                    hidden.value = `${date.y}-${pad(date.m)}-${pad(date.d)}`;
                    clearFieldError(wrap);
                };

                const step = (key, dir) => {
                    if (key === "d") {
                        const max = daysIn(date.y, date.m);
                        date.d = ((date.d - 1 + dir + max) % max) + 1;
                    } else if (key === "m") {
                        date.m = ((date.m - 1 + dir + 12) % 12) + 1;
                    } else {
                        date.y += dir;
                    }
                    render();
                };

                const makePart = (key, label, editable) => {
                    const box = document.createElement("div");
                    box.className = "date-stepper";
                    const cap = document.createElement("span");
                    cap.className = "date-stepper-label";
                    cap.textContent = label;
                    const ctl = document.createElement("div");
                    ctl.className = "date-stepper-ctl";
                    const minus = document.createElement("button");
                    minus.type = "button"; minus.textContent = "\u2212";
                    const plus = document.createElement("button");
                    plus.type = "button"; plus.textContent = "+";
                    let val;
                    if (editable) {
                        val = document.createElement("input");
                        val.type = "text";
                        val.maxLength = 4;
                        val.inputMode = "numeric";
                        val.addEventListener("input", () => {
                            val.value = val.value.replace(/\D/g, "").slice(0, 4);
                            if (val.value.length === 4) {
                                date.y = +val.value;
                                const typed = val.value;
                                render();
                                if (+typed >= minY && +typed <= maxY) val.value = typed;
                            }
                        });
                        val.addEventListener("blur", () => { val.value = String(date.y); render(); });
                    } else {
                        val = document.createElement("span");
                        val.className = "date-stepper-value";
                    }
                    // hold to repeat
                    [[minus, -1], [plus, 1]].forEach(([btn, dir]) => {
                        let t1 = null, t2 = null;
                        const stop = () => { clearTimeout(t1); clearInterval(t2); t1 = t2 = null; };
                        btn.addEventListener("mousedown", (e) => {
                            e.preventDefault();
                            step(key, dir);
                            t1 = setTimeout(() => { t2 = setInterval(() => step(key, dir), 70); }, 350);
                        });
                        btn.addEventListener("mouseup", stop);
                        btn.addEventListener("mouseleave", stop);
                    });
                    ctl.append(minus, val, plus);
                    box.append(cap, ctl);
                    row.appendChild(box);
                    parts[key] = val;
                };

                makePart("d", strings.day, false);
                makePart("m", strings.month, false);
                makePart("y", strings.year, true);
                render();
                wrap.appendChild(row);
                wrap.appendChild(hidden);
            } else {
                const input = document.createElement("input");
                input.type = "text";
                input.placeholder = f.placeholder || "";
                if (f.default) input.value = f.default;
                input.dataset.index = i;
                wrap.appendChild(input);
            }

            dialogFields.appendChild(wrap);
        });

        show(app);
        show(dialogModal);
        const firstInput = dialogFields.querySelector("input:not([type=hidden]), .dd-head");
        if (firstInput) firstInput.focus();
    }

    function hideOverlayOrApp(overlayEl) {
        hide(overlayEl);
        if (menuPanel.classList.contains("hidden") && charInfoPanel.classList.contains("hidden")) {
            hide(app);
        }
    }

    function clearFieldError(wrap) {
        const err = wrap.querySelector(".field-error");
        if (err) err.remove();
    }

    function showFieldError(wrap, text) {
        clearFieldError(wrap);
        const err = document.createElement("div");
        err.className = "field-error";
        err.textContent = text;
        wrap.appendChild(err);
    }

    dialogSubmit.addEventListener("click", () => {
        const inputs = Array.from(dialogFields.querySelectorAll("[data-index]"))
            .sort((a, b) => Number(a.dataset.index) - Number(b.dataset.index));
        const values = inputs.map((inp) => inp.value);
        let valid = true;
        dialogFieldDefs.forEach((f, i) => {
            const wrap = inputs[i].parentElement;
            const value = values[i].trim();
            clearFieldError(wrap);
            if (f.required && !value) {
                showFieldError(wrap, strings.required);
                valid = false;
            } else if (f.type === "date" && value && ((f.min && value < f.min) || (f.max && value > f.max))) {
                const range = [f.min || "...", f.max || "..."];
                showFieldError(wrap, strings.dateRange.replace(/%s/g, () => range.shift()));
                valid = false;
            }
        });
        if (!valid) return;
        hideOverlayOrApp(dialogModal);
        post("dialogSubmit", { values });
    });

    dialogCancel.addEventListener("click", () => {
        hideOverlayOrApp(dialogModal);
        post("dialogCancel", {});
    });

    function openAlert(msg) {
        alertTitle.textContent = msg.header || "";
        alertCancel.style.display = msg.cancel === false ? "none" : "inline-block";
        show(app);
        show(alertModal);
    }

    alertConfirm.addEventListener("click", () => {
        hideOverlayOrApp(alertModal);
        post("alertConfirm", {});
    });

    alertCancel.addEventListener("click", () => {
        hideOverlayOrApp(alertModal);
        post("alertCancel", {});
    });

    function openSpawnSelect(msg) {
        spawnSelectTitle.textContent = msg.title || "";
        spawnSelectSubtitle.textContent = msg.subtitle || "";
        spawnSelectCards.innerHTML = "";

        (msg.elements || []).forEach((el) => {
            const card = document.createElement("div");
            card.className = el.image ? "spawn-card" : "spawn-card no-image";
            card.tabIndex = 0;

            const img = document.createElement("div");
            img.className = "spawn-card-img";
            if (el.image) img.style.backgroundImage = `url("${encodeURI(el.image).replace(/"/g, '%22')}")`;
            card.appendChild(img);

            const body = document.createElement("div");
            body.className = "spawn-card-body";
            card.appendChild(body);

            const label = document.createElement("div");
            label.className = "spawn-card-label";
            label.textContent = el.label || "";
            body.appendChild(label);

            const desc = stripTags(el.desc);
            if (desc) {
                const descEl = document.createElement("div");
                descEl.className = "spawn-card-desc";
                descEl.textContent = desc;
                body.appendChild(descEl);
            }

            const select = () => post("spawnSelect", { value: el.value });
            card.addEventListener("click", select);
            card.addEventListener("keydown", (ev) => {
                if (ev.key === "Enter" || ev.key === " ") {
                    ev.preventDefault();
                    select();
                }
            });

            spawnSelectCards.appendChild(card);
        });

        show(spawnSelectPanel);
    }

    function closeSpawnSelect() {
        hide(spawnSelectPanel);
    }

    function showLoadingScreen(msg) {
        loadingText.textContent = (msg && msg.text) || "";
        show(loadingScreen);
    }

    function hideLoadingScreen() {
        hide(loadingScreen);
    }

    function bindCameraMoveButton(btn, direction) {
        if (!btn) return;

        let active = false;

        function start(ev) {
            if (ev) ev.preventDefault();
            if (active) return;
            active = true;
            btn.classList.add("pressed");
            post("cameraMoveStart", { direction });
        }

        function stop() {
            if (!active) return;
            active = false;
            btn.classList.remove("pressed");
            post("cameraMoveStop", {});
        }

        btn.addEventListener("mousedown", start);
        btn.addEventListener("mouseup", stop);
        btn.addEventListener("mouseleave", stop);
        btn.addEventListener("touchstart", start, { passive: false });
        btn.addEventListener("touchend", stop);
        btn.addEventListener("touchcancel", stop);
    }

    bindCameraMoveButton(camUpBtn, "up");
    bindCameraMoveButton(camDownBtn, "down");
    bindCameraMoveButton(camZoomInBtn, "zoomin");
    bindCameraMoveButton(camZoomOutBtn, "zoomout");
    bindCameraMoveButton(camRotateLeftBtn, "rotateleft");
    bindCameraMoveButton(camRotateRightBtn, "rotateright");

    if (camResetBtn) {
        camResetBtn.addEventListener("click", (ev) => {
            ev.preventDefault();
            post("cameraReset", {});
        });
    }

    window.addEventListener("mouseup", () => post("cameraMoveStop", {}));
    window.addEventListener("blur", () => post("cameraMoveStop", {}));

    btnBack.addEventListener("click", () => post("back", {}));

    document.addEventListener("keydown", (ev) => {
        const dialogOpen = !dialogModal.classList.contains("hidden");
        const alertOpen = !alertModal.classList.contains("hidden");
        if (ev.key === "Escape") {
            if (dialogOpen) {
                dialogCancel.click();
            } else if (alertOpen) {
                alertCancel.click();
            } else if (!app.classList.contains("hidden") && !menuPanel.classList.contains("hidden")) {
                post("back", {});
            }
        } else if (ev.key === "Enter" && !ev.repeat && dialogOpen && ev.target.tagName === "INPUT") {
            ev.preventDefault();
            dialogSubmit.click();
        }
    });

    window.addEventListener("message", (event) => {
        const msg = event.data;
        if (!msg || !msg.action) return;

        switch (msg.action) {
            case "openMenu": renderMenu(msg); break;
            case "closeAll": closeAll(); break;
            case "showCharInfo": showCharInfo(msg); break;
            case "hideCharInfo": hideCharInfo(); break;
            case "dialog": openDialog(msg); break;
            case "alert": openAlert(msg); break;
            case "setLocale": applyLocale(msg); break;
            case "showLoadingScreen": showLoadingScreen(msg); break;
            case "hideLoadingScreen": hideLoadingScreen(); break;
            case "openSpawnSelect": openSpawnSelect(msg); break;
            case "closeSpawnSelect": closeSpawnSelect(); break;
        }
    });

    post("uiReady", {});
})();
