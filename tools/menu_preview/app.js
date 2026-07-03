const ASSETS_ROOT = "../../assets";
const ICON_SIZE = 64;
const POSITIONS = [
  { label: "top-left (0,0)", x: 0, y: 0, value: "0,0" },
  { label: "top-right (64,0)", x: 64, y: 0, value: "64,0" },
  { label: "bottom-left (0,64)", x: 0, y: 64, value: "0,64" },
  { label: "bottom-right (64,64)", x: 64, y: 64, value: "64,64" },
  { label: "custom", value: "custom" },
];

const state = {
  registry: null,
  settings: {
    texturepack: "default",
    overlaypacks: [{ name: "status_icons", x: 40, y: 0, scale: 1 }],
  },
  selectedItem: "antidama1",
  imageCache: new Map(),
};

const els = {
  viewport: document.querySelector(".game-viewport"),
  texturepackSelect: document.querySelector("#texturepackSelect"),
  itemSelect: document.querySelector("#itemSelect"),
  overlayList: document.querySelector("#overlayList"),
  addOverlay: document.querySelector("#addOverlay"),
  removeOverlay: document.querySelector("#removeOverlay"),
  iconCanvas: document.querySelector("#iconCanvas"),
  inspectionRows: document.querySelector("#inspectionRows"),
  exportJson: document.querySelector("#exportJson"),
  copyExport: document.querySelector("#copyExport"),
  debugToggle: document.querySelector("#debugToggle"),
  overlayRowTemplate: document.querySelector("#overlayRowTemplate"),
};

function clamp(value, minValue, maxValue) {
  return Math.max(minValue, Math.min(maxValue, value));
}

function round(value) {
  return Math.floor(value + 0.5);
}

function snap(value, step) {
  return Math.floor(value / step + 0.5) * step;
}

async function fetchJson(path) {
  const response = await fetch(path);
  if (!response.ok) {
    throw new Error(`Failed to load ${path}: ${response.status}`);
  }
  return response.json();
}

async function loadImage(path) {
  if (state.imageCache.has(path)) {
    return state.imageCache.get(path);
  }

  const image = new Image();
  image.decoding = "async";
  image.src = path;
  const promise = image.decode().then(() => image);
  state.imageCache.set(path, promise);
  return promise;
}

async function loadRegistry() {
  const texturepackNames = await fetchJson(`${ASSETS_ROOT}/texturepacks/index.json`);
  const overlaypackNames = await fetchJson(`${ASSETS_ROOT}/overlaypacks/index.json`);
  const texturepacks = {};
  const overlaypacks = {};

  await Promise.all(
    texturepackNames.map(async (name) => {
      const path = `${ASSETS_ROOT}/texturepacks/${name}`;
      texturepacks[name] = {
        name,
        path,
        iconsPath: `${path}/icons.png`,
        itemAtlas: await fetchJson(`${path}/item_atlas.json`),
      };
    }),
  );

  await Promise.all(
    overlaypackNames.map(async (name) => {
      const path = `${ASSETS_ROOT}/overlaypacks/${name}`;
      const itemOverlays = {};
      await Promise.all(
        texturepackNames.map(async (texturepackName) => {
          itemOverlays[texturepackName] = await fetchJson(`${path}/item_overlays/${texturepackName}.json`);
        }),
      );
      overlaypacks[name] = {
        name,
        path,
        atlasPath: `${path}/atlas.png`,
        overlayAtlas: await fetchJson(`${path}/overlay_atlas.json`),
        itemOverlays,
      };
    }),
  );

  return { texturepackNames, overlaypackNames, texturepacks, overlaypacks };
}

function replaceOptions(select, options, selectedValue) {
  select.replaceChildren();
  for (const optionValue of options) {
    const option = document.createElement("option");
    option.value = optionValue;
    option.textContent = optionValue;
    option.selected = optionValue === selectedValue;
    select.append(option);
  }
}

function findItem(texturepack, itemName) {
  return texturepack?.itemAtlas.find((item) => item.item === itemName) ?? null;
}

function chooseItem(items, selectedItem) {
  if (items.includes(selectedItem)) return selectedItem;
  if (items.includes("antidama1")) return "antidama1";
  return items[0] ?? "";
}

function findOverlaypackIndex(name) {
  return state.settings.overlaypacks.findIndex((setting) => setting.name === name);
}

function getAvailableOverlaypackNames(currentName = null) {
  return state.registry.overlaypackNames.filter(
    (name) => name === currentName || findOverlaypackIndex(name) === -1,
  );
}

function findItemOverlayName(overlaypack, texturepackName, itemName) {
  return overlaypack.itemOverlays[texturepackName]?.find((itemOverlay) => itemOverlay.item === itemName)?.overlay ?? null;
}

function findOverlayAtlasItem(overlaypack, overlayName) {
  return overlaypack.overlayAtlas.find((overlay) => overlay.overlay === overlayName) ?? null;
}

function createOverlayLayer(overlay, setting, overlaypack) {
  if (setting.scale <= 0) return null;

  const scaledWidth = Math.max(1, round(overlay.width * setting.scale));
  const scaledHeight = Math.max(1, round(overlay.height * setting.scale));
  const targetWidth = Math.min(ICON_SIZE, scaledWidth);
  const targetHeight = Math.min(ICON_SIZE, scaledHeight);
  let sourceWidth = overlay.width;
  let sourceHeight = overlay.height;

  if (targetWidth < scaledWidth) {
    sourceWidth = Math.max(1, Math.min(overlay.width, Math.floor(targetWidth / setting.scale)));
  }
  if (targetHeight < scaledHeight) {
    sourceHeight = Math.max(1, Math.min(overlay.height, Math.floor(targetHeight / setting.scale)));
  }

  return {
    atlasPath: overlaypack.atlasPath,
    sourceX: overlay.x,
    sourceY: overlay.y,
    sourceWidth,
    sourceHeight,
    targetX: round(clamp(setting.x, 0, ICON_SIZE - targetWidth)),
    targetY: round(clamp(setting.y, 0, ICON_SIZE - targetHeight)),
    targetWidth,
    targetHeight,
  };
}

function renderPlan(itemName) {
  const texturepack = state.registry.texturepacks[state.settings.texturepack];
  const item = findItem(texturepack, itemName);
  if (!item) return null;

  const overlays = [];
  for (const setting of state.settings.overlaypacks) {
    const overlaypack = state.registry.overlaypacks[setting.name];
    if (!overlaypack) continue;

    const overlayName = findItemOverlayName(overlaypack, state.settings.texturepack, itemName);
    const overlay = overlayName ? findOverlayAtlasItem(overlaypack, overlayName) : null;
    const layer = overlay ? createOverlayLayer(overlay, setting, overlaypack) : null;
    if (layer) overlays.push(layer);
  }

  return {
    item: item.item,
    width: ICON_SIZE,
    height: ICON_SIZE,
    base: {
      atlasPath: texturepack.iconsPath,
      sourceX: item.icon_x,
      sourceY: item.icon_y,
      sourceWidth: item.icon_width,
      sourceHeight: item.icon_height,
      targetX: 0,
      targetY: 0,
      targetWidth: ICON_SIZE,
      targetHeight: ICON_SIZE,
    },
    overlays,
  };
}

async function drawLayer(ctx, layer) {
  const image = await loadImage(layer.atlasPath);
  ctx.drawImage(
    image,
    layer.sourceX,
    layer.sourceY,
    layer.sourceWidth,
    layer.sourceHeight,
    layer.targetX,
    layer.targetY,
    layer.targetWidth,
    layer.targetHeight,
  );
}

async function drawPreview() {
  const ctx = els.iconCanvas.getContext("2d");
  ctx.clearRect(0, 0, ICON_SIZE, ICON_SIZE);
  ctx.imageSmoothingEnabled = false;

  const plan = renderPlan(state.selectedItem);
  if (!plan) return;

  await drawLayer(ctx, plan.base);
  for (const layer of plan.overlays) {
    await drawLayer(ctx, layer);
  }
}

function setPositionSelect(select, setting) {
  const found = POSITIONS.find((position) => position.x === setting.x && position.y === setting.y);
  select.value = found?.value ?? "custom";
}

function renderOverlayRows() {
  els.overlayList.replaceChildren();

  state.settings.overlaypacks.forEach((setting, index) => {
    const row = els.overlayRowTemplate.content.firstElementChild.cloneNode(true);
    const overlayName = row.querySelector(".overlay-name");
    const overlayPosition = row.querySelector(".overlay-position");
    const scale = row.querySelector(".scale");
    const x = row.querySelector(".x");
    const y = row.querySelector(".y");
    const scaleValue = row.querySelector(".scale-value");
    const xValue = row.querySelector(".x-value");
    const yValue = row.querySelector(".y-value");

    replaceOptions(overlayName, getAvailableOverlaypackNames(setting.name), setting.name);
    overlayName.addEventListener("change", () => {
      setting.name = overlayName.value;
      update();
    });

    setPositionSelect(overlayPosition, setting);
    overlayPosition.addEventListener("change", () => {
      const position = POSITIONS.find((item) => item.value === overlayPosition.value);
      if (position?.x !== undefined && position?.y !== undefined) {
        setting.x = position.x;
        setting.y = position.y;
        update();
      }
    });

    const wireSlider = (input, output, formatter, onChange) => {
      input.value = String(onChange());
      output.value = formatter(Number(input.value));
      input.addEventListener("input", () => {
        const nextValue = Number(input.value);
        output.value = formatter(nextValue);
        onChange(nextValue);
        if (input === x || input === y) overlayPosition.value = "custom";
        void drawPreview();
        updateExport();
      });
    };

    wireSlider(scale, scaleValue, (value) => value.toFixed(1), (nextValue) => {
      if (nextValue !== undefined) setting.scale = snap(nextValue, 0.1);
      return setting.scale;
    });
    wireSlider(x, xValue, (value) => String(round(value)), (nextValue) => {
      if (nextValue !== undefined) setting.x = round(nextValue);
      return setting.x;
    });
    wireSlider(y, yValue, (value) => String(round(value)), (nextValue) => {
      if (nextValue !== undefined) setting.y = round(nextValue);
      return setting.y;
    });

    row.dataset.overlayIndex = String(index);
    els.overlayList.append(row);
  });

  els.addOverlay.disabled = getAvailableOverlaypackNames().length === 0;
  els.removeOverlay.disabled = state.settings.overlaypacks.length === 0;
}

function detectOverflow() {
  const nodes = Array.from(document.querySelectorAll(".bt-window label, .bt-window button, .bt-window h1, .bt-window h2, .bt-window option"));
  return nodes.filter((node) => node.scrollWidth > node.clientWidth + 1 || node.scrollHeight > node.clientHeight + 1).length;
}

function updateInspection() {
  const plan = renderPlan(state.selectedItem);
  const rows = [
    ["texturepack", state.settings.texturepack],
    ["item", state.selectedItem || "-"],
    ["overlay rows", String(state.settings.overlaypacks.length)],
    ["rendered layers", plan ? String(1 + plan.overlays.length) : "0"],
    ["text overflow", String(detectOverflow())],
  ];

  els.inspectionRows.replaceChildren(
    ...rows.map(([label, value]) => {
      const row = document.createElement("div");
      row.className = "inspection-row";
      if (label === "text overflow" && value !== "0") row.classList.add("overflow-warning");
      row.innerHTML = `<span>${label}</span><strong>${value}</strong>`;
      return row;
    }),
  );
}

function getLayoutExport() {
  return {
    componentSet: ["GUI.Frame", "GUILayoutGroup", "GUITextBlock", "GUIDropDown", "GUIListBox", "GUIScrollBar", "GUIButton", "GUIScissorComponent", "GUIImage"],
    layout: {
      root: { type: "Frame", size: [0.56, 0.64], anchor: "Center" },
      content: { type: "LayoutGroup", direction: "vertical", size: [0.97, 0.97], spacing: 0.025 },
      title: { size: [1, 0.07], text: "Medical Icons" },
      body: {
        size: [1, 0.72],
        direction: "horizontal",
        spacing: 0.025,
        columns: [
          { id: "settings", size: [0.55, 1] },
          { id: "preview", size: [0.42, 1] },
        ],
      },
      actions: { size: [1, 0.1], buttons: ["Cancel", "Apply"] },
    },
    settings: structuredClone(state.settings),
    selectedItem: state.selectedItem,
  };
}

function updateExport() {
  els.exportJson.textContent = JSON.stringify(getLayoutExport(), null, 2);
}

function updateTexturepackSelect() {
  replaceOptions(els.texturepackSelect, state.registry.texturepackNames, state.settings.texturepack);
}

function updateItemSelect() {
  const texturepack = state.registry.texturepacks[state.settings.texturepack];
  const itemNames = texturepack.itemAtlas.map((item) => item.item);
  state.selectedItem = chooseItem(itemNames, state.selectedItem);
  replaceOptions(els.itemSelect, itemNames, state.selectedItem);
}

function update() {
  updateTexturepackSelect();
  updateItemSelect();
  renderOverlayRows();
  void drawPreview().then(updateInspection);
  updateExport();
}

function bindEvents() {
  els.texturepackSelect.addEventListener("change", () => {
    state.settings.texturepack = els.texturepackSelect.value;
    update();
  });

  els.itemSelect.addEventListener("change", () => {
    state.selectedItem = els.itemSelect.value;
    void drawPreview().then(updateInspection);
    updateExport();
  });

  els.addOverlay.addEventListener("click", () => {
    const [name] = getAvailableOverlaypackNames();
    if (!name) return;
    state.settings.overlaypacks.push({ name, x: 0, y: 0, scale: 1 });
    update();
  });

  els.removeOverlay.addEventListener("click", () => {
    state.settings.overlaypacks.pop();
    update();
  });

  els.copyExport.addEventListener("click", async () => {
    await navigator.clipboard.writeText(els.exportJson.textContent);
    els.copyExport.textContent = "Copied";
    window.setTimeout(() => {
      els.copyExport.textContent = "Copy JSON";
    }, 900);
  });

  els.debugToggle.addEventListener("change", () => {
    document.body.classList.toggle("debug-off", !els.debugToggle.checked);
  });

  for (const button of document.querySelectorAll(".viewport-preset")) {
    button.addEventListener("click", () => {
      document.querySelector(".viewport-preset.active")?.classList.remove("active");
      button.classList.add("active");
      els.viewport.dataset.preset = button.dataset.size;
      window.setTimeout(updateInspection, 0);
    });
  }
}

async function main() {
  bindEvents();
  state.registry = await loadRegistry();
  if (!state.registry.texturepackNames.includes(state.settings.texturepack)) {
    state.settings.texturepack = state.registry.texturepackNames[0];
  }
  update();
}

main().catch((error) => {
  els.inspectionRows.textContent = error instanceof Error ? error.message : String(error);
});
