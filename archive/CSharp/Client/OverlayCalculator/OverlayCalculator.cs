using System;

namespace MedicalIcons
{
    // Pure geometry helper for placing already-prepared overlay content inside a container.
    // It does not know about textures, atlases, item names, scaling, or rendering APIs.
    // Error codes:
    // - null_request
    // - invalid_container_size
    // - invalid_content_size
    // - invalid_desired_position
    public sealed class OverlayCalculatorException : Exception
    {
        public string Code { get; private set; }

        public OverlayCalculatorException(string code, string message)
            : base(message)
        {
            Code = code;
        }
    }

    public sealed class OverlayCalculatorCoords
    {
        public int X { get; set; }
        public int Y { get; set; }

        public OverlayCalculatorCoords() { }

        public OverlayCalculatorCoords(int x, int y)
        {
            X = x;
            Y = y;
        }

        // LuaCs-friendly factory that accepts only primitive Lua values.
        public static OverlayCalculatorCoords init(int x, int y)
        {
            return new OverlayCalculatorCoords(x, y);
        }
    }

    public sealed class OverlayCalculatorRect
    {
        public int X { get; set; }
        public int Y { get; set; }
        public int Width { get; set; }
        public int Height { get; set; }

        public OverlayCalculatorRect() { }

        public OverlayCalculatorRect(int x, int y, int width, int height)
        {
            X = x;
            Y = y;
            Width = width;
            Height = height;
        }
    }

    public sealed class OverlayCalculatorRequest
    {
        // ContainerSize and ContentSize use X/Y as width/height.
        public OverlayCalculatorCoords ContainerSize { get; set; }

        // The final overlay content size after the caller has applied scale or other transforms.
        public OverlayCalculatorCoords ContentSize { get; set; }

        // The caller's requested top-left content position inside the container.
        public OverlayCalculatorCoords DesiredPosition { get; set; }

        public OverlayCalculatorRequest() { }

        public OverlayCalculatorRequest(
            OverlayCalculatorCoords containerSize,
            OverlayCalculatorCoords contentSize,
            OverlayCalculatorCoords desiredPosition)
        {
            ContainerSize = containerSize;
            ContentSize = contentSize;
            DesiredPosition = desiredPosition;
        }

        // LuaCs-friendly factory that accepts already-created DTO values.
        public static OverlayCalculatorRequest init(
            OverlayCalculatorCoords containerSize,
            OverlayCalculatorCoords contentSize,
            OverlayCalculatorCoords desiredPosition)
        {
            return new OverlayCalculatorRequest(
                containerSize,
                contentSize,
                desiredPosition);
        }
    }

    public sealed class OverlayCalculatorResult
    {
        // The visible rectangle inside the prepared content.
        public OverlayCalculatorRect SourceRect { get; set; }

        // Where SourceRect should be drawn inside the container, without additional scaling.
        public OverlayCalculatorCoords TargetPosition { get; set; }

        public OverlayCalculatorResult() { }

        public OverlayCalculatorResult(OverlayCalculatorRect sourceRect, OverlayCalculatorCoords targetPosition)
        {
            SourceRect = sourceRect;
            TargetPosition = targetPosition;
        }
    }

    // Request for placing scaled source content while still reporting the visible
    // rectangle in the original, unscaled source coordinate space.
    public sealed class OverlayCalculatorScaledSourceRequest
    {
        // ContainerSize and SourceSize use X/Y as width/height.
        public OverlayCalculatorCoords ContainerSize { get; set; }
        public OverlayCalculatorCoords SourceSize { get; set; }

        // The caller's requested top-left scaled content position inside the container.
        public OverlayCalculatorCoords DesiredPosition { get; set; }
        public double Scale { get; set; } = 1d;

        public OverlayCalculatorScaledSourceRequest() { }

        public OverlayCalculatorScaledSourceRequest(
            OverlayCalculatorCoords containerSize,
            OverlayCalculatorCoords sourceSize,
            OverlayCalculatorCoords desiredPosition,
            double scale)
        {
            ContainerSize = containerSize;
            SourceSize = sourceSize;
            DesiredPosition = desiredPosition;
            Scale = scale;
        }
    }

    // Draw-ready result for scaled source content. SourceRect is in source pixels;
    // TargetRect is in container pixels and includes the scaled visible size.
    public sealed class OverlayCalculatorScaledSourceResult
    {
        public OverlayCalculatorRect SourceRect { get; set; }
        public OverlayCalculatorRect TargetRect { get; set; }

        public OverlayCalculatorScaledSourceResult() { }

        public OverlayCalculatorScaledSourceResult(OverlayCalculatorRect sourceRect, OverlayCalculatorRect targetRect)
        {
            SourceRect = sourceRect;
            TargetRect = targetRect;
        }
    }

    public static class OverlayCalculator
    {
        // Returns a draw-ready placement: take SourceRect from prepared content and
        // place it at TargetPosition inside the container. Width and height are carried
        // only by SourceRect because the calculator does not resize content.
        public static OverlayCalculatorResult Calculate(OverlayCalculatorRequest request)
        {
            ValidateRequest(request);

            CalculateAxis(
                request.ContainerSize.X,
                request.ContentSize.X,
                request.DesiredPosition.X,
                out int sourceX,
                out int targetX,
                out int visibleWidth);
            CalculateAxis(
                request.ContainerSize.Y,
                request.ContentSize.Y,
                request.DesiredPosition.Y,
                out int sourceY,
                out int targetY,
                out int visibleHeight);

            return new OverlayCalculatorResult(
                new OverlayCalculatorRect(sourceX, sourceY, visibleWidth, visibleHeight),
                new OverlayCalculatorCoords(targetX, targetY));
        }

        // Returns a draw-ready placement for callers that start with an unscaled
        // source rectangle, draw it at Scale, and need cropped source pixels back.
        public static OverlayCalculatorScaledSourceResult CalculateScaledSource(OverlayCalculatorScaledSourceRequest request)
        {
            ValidateScaledSourceRequest(request);

            int scaledWidth = Math.Max(1, Round(request.SourceSize.X * request.Scale));
            int scaledHeight = Math.Max(1, Round(request.SourceSize.Y * request.Scale));
            OverlayCalculatorResult scaledPlacement = Calculate(new OverlayCalculatorRequest(
                request.ContainerSize,
                new OverlayCalculatorCoords(scaledWidth, scaledHeight),
                request.DesiredPosition));

            OverlayCalculatorRect sourceRect = MapScaledRectToSource(
                scaledPlacement.SourceRect,
                request.SourceSize,
                request.Scale);

            return new OverlayCalculatorScaledSourceResult(
                sourceRect,
                new OverlayCalculatorRect(
                    scaledPlacement.TargetPosition.X,
                    scaledPlacement.TargetPosition.Y,
                    scaledPlacement.SourceRect.Width,
                    scaledPlacement.SourceRect.Height));
        }

        // Maps a clipped rectangle from scaled content pixels back into original
        // source pixels while keeping the rectangle inside source bounds.
        private static OverlayCalculatorRect MapScaledRectToSource(
            OverlayCalculatorRect scaledRect,
            OverlayCalculatorCoords sourceSize,
            double scale)
        {
            int sourceX = Math.Min(
                sourceSize.X - 1,
                (int)Math.Floor(scaledRect.X / scale));
            int sourceY = Math.Min(
                sourceSize.Y - 1,
                (int)Math.Floor(scaledRect.Y / scale));
            int sourceWidth = Math.Max(
                1,
                Math.Min(
                    sourceSize.X - sourceX,
                    (int)Math.Floor(scaledRect.Width / scale)));
            int sourceHeight = Math.Max(
                1,
                Math.Min(
                    sourceSize.Y - sourceY,
                    (int)Math.Floor(scaledRect.Height / scale)));

            return new OverlayCalculatorRect(sourceX, sourceY, sourceWidth, sourceHeight);
        }

        private static void CalculateAxis(
            int containerSize,
            int contentSize,
            int desiredOffset,
            out int sourceOffset,
            out int targetOffset,
            out int visibleSize)
        {
            // If content fits, clamp it between 0 and the free space.
            // If content is larger, clamp it between the negative overflow and 0,
            // letting the result describe the cropped visible part.
            int minOffset = Math.Min(0, containerSize - contentSize);
            int maxOffset = Math.Max(0, containerSize - contentSize);
            int contentOffset = Clamp(desiredOffset, minOffset, maxOffset);

            sourceOffset = Math.Max(0, -contentOffset);
            targetOffset = Math.Max(0, contentOffset);
            visibleSize = Math.Min(contentSize - sourceOffset, containerSize - targetOffset);
        }

        private static void ValidateRequest(OverlayCalculatorRequest request)
        {
            if (request == null)
            {
                throw new OverlayCalculatorException("null_request", "Overlay placement request must not be null.");
            }

            ValidateSize(request.ContainerSize, "invalid_container_size", "Container size");
            ValidateSize(request.ContentSize, "invalid_content_size", "Content size");

            if (request.DesiredPosition == null)
            {
                throw new OverlayCalculatorException(
                    "invalid_desired_position",
                    "Desired position must contain x and y values.");
            }
        }

        private static void ValidateSize(OverlayCalculatorCoords size, string code, string label)
        {
            if (size == null || size.X <= 0 || size.Y <= 0)
            {
                throw new OverlayCalculatorException(code, label + " x and y must be positive.");
            }
        }

        private static void ValidateScaledSourceRequest(OverlayCalculatorScaledSourceRequest request)
        {
            if (request == null)
            {
                throw new OverlayCalculatorException("null_request", "Scaled overlay placement request must not be null.");
            }

            ValidateSize(request.ContainerSize, "invalid_container_size", "Container size");
            ValidateSize(request.SourceSize, "invalid_content_size", "Source size");

            if (request.DesiredPosition == null)
            {
                throw new OverlayCalculatorException(
                    "invalid_desired_position",
                    "Desired position must contain x and y values.");
            }

            if (double.IsNaN(request.Scale) || double.IsInfinity(request.Scale) || request.Scale <= 0d)
            {
                throw new OverlayCalculatorException("invalid_scale", "Scale must be a positive finite number.");
            }
        }

        private static int Clamp(int value, int minValue, int maxValue)
        {
            if (value < minValue)
            {
                return minValue;
            }
            if (value > maxValue)
            {
                return maxValue;
            }
            return value;
        }

        private static int Round(double value)
        {
            return (int)Math.Floor(value + 0.5d);
        }
    }
}
